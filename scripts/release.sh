#!/bin/bash
# Builds the signed release zip into build/release/, with a copy of site/install.sh stamped with its version and
# SHA-256. site/install.sh itself is written only after a release has been created.
#
#   scripts/release.sh             build and package only; needs a clean planner checkout tagged v<MARKETING_VERSION>
#   scripts/release.sh --dry-run   the same from any state, for testing; the zip says dry-run
#   scripts/release.sh --publish   package, then create the GitHub release after you type a confirmation
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
repo=harshaanNihal/lazynotch
installer=site/install.sh
out="$root/build/release"

die() { echo "release: $*" >&2; exit 1; }

dry=0 publish=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry=1 ;;
    --publish) publish=1 ;;
    *) die "unknown option $arg" ;;
  esac
done
[ "$dry$publish" != 11 ] || die "a dry run cannot be published."

version="$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' lazynotch/lazynotch.xcodeproj/project.pbxproj | sort -u)"
# The app's new-version check reads only three-part tags.
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "expected one three-part MARKETING_VERSION (1.2.3) in the project, got: $version"
commit="$(git rev-parse HEAD)"

if [ "$dry" = 0 ]; then
  [ -z "$(git status --porcelain)" ] || die "the working tree has uncommitted changes."
  git tag --points-at HEAD | grep -qx "v$version" || die "HEAD is not tagged v$version."
  [ "$(git symbolic-ref --short -q HEAD)" = planner ] || die "releases are made from the planner branch."
fi

# The installer holds the only copy of the certificate hash. A self-signed certificate is not listed as "valid", so no -v.
cert="$(sed -n 's/^CERT_SHA1="\([0-9a-f]\{40\}\)"$/\1/p' "$installer")"
[ -n "$cert" ] || die "no CERT_SHA1 in $installer."
security find-identity -p codesigning | grep -qi " $cert " ||
  die "the signing certificate $cert is not in your keychain. A release is never signed ad hoc."

if [ "$publish" = 1 ]; then
  # The release notes name HEAD as the source, so the tag on GitHub has to be that commit.
  remote="$(git ls-remote "https://github.com/$repo" "refs/tags/v$version" "refs/tags/v$version^{}" | tail -n 1 | cut -f 1)"
  [ "$remote" = "$commit" ] || die "tag v$version on GitHub is missing or is not $commit. Push only the tag first: pushing planner publishes the website."
  ! gh release view -R "$repo" "v$version" >/dev/null 2>&1 || die "release v$version already exists."
fi

name="lazynotch-$version"
[ "$dry" = 0 ] || name="$name-dry-run"

scripts/build-local.sh

rm -rf "$out"
app="$out/lazyNotch.app"
mkdir -p "$out"
ditto build/Build/Products/Release/lazynotch.app "$app"

licenses="$app/Contents/Resources/Licenses"
mkdir "$licenses"
cp LICENSE "$licenses/GPL-3.0.txt"
cp THIRD_PARTY.md docs/third-party-licenses.md "$licenses/"
cp third_party/mediaremote-adapter/LICENSE "$licenses/mediaremote-adapter-BSD-3-Clause.txt"
cp third_party/pierre-trees/LICENSE.md "$licenses/pierre-trees-Apache-2.0.md"
cp third_party/pierre-trees/NOTICE.md "$licenses/pierre-trees-NOTICE.md"
cp lazynotch/lazynotch/Extensions/Mascots/CREDITS.md "$licenses/mascot-CREDITS.md"

# Signing again seals the licences. The source entitlements also drop get-task-allow, which Xcode adds to local
# builds and which lets other programs attach to the app.
codesign --force --sign "$cert" --entitlements lazynotch/lazynotch/lazynotch.entitlements "$app"
codesign --verify --deep --strict -R="identifier \"com.lazynotch.app\" and certificate leaf = H\"$cert\"" "$app"

ditto -c -k --keepParent "$app" "$out/$name.zip"
(cd "$out" && shasum -a 256 "$name.zip" > "$name.zip.sha256")
sha="$(cut -d ' ' -f 1 "$out/$name.zip.sha256")"
url="https://github.com/$repo/releases/download/v$version/$name.zip"

sed -e "s|^VERSION=.*|VERSION=\"$version\"|" -e "s|^SHA256=.*|SHA256=\"$sha\"|" -e "s|^URL=.*|URL=\"$url\"|" \
  "$installer" > "$out/install.sh"

# Last check: the stamped installer must accept the zip that was just made.
check="$(mktemp -d "${TMPDIR:-/tmp}/lazynotch-check.XXXXXX")"
trap 'rm -rf "$check"' EXIT
LAZYNOTCH_INSTALL_DIR="$check" LAZYNOTCH_SOURCE_DIR="$out" /bin/bash "$out/install.sh" >/dev/null ||
  die "the installer rejected the new zip."

echo "packaged $out/$name.zip"
echo "sha256   $sha"
if [ "$dry" = 1 ]; then
  echo "DRY RUN: not a release. $installer is unchanged; the stamped copy is $out/install.sh"
  exit 0
fi
[ "$publish" = 1 ] || { echo "Nothing was published and $installer is unchanged. To publish: scripts/release.sh --publish"; exit 0; }

notes="Install or update (macOS 15 or later, Apple silicon):

    curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash

Source code (GPL-3.0): https://github.com/$repo/tree/$commit
Built from commit $commit.
SHA-256 of $name.zip: $sha"

cat <<EOF

This will create the public release v$version on github.com/$repo with:
  $out/$name.zip
  $out/$name.zip.sha256
Release notes:
$notes

EOF
read -r -p "Type 'publish v$version' to continue: " answer || answer=""
[ "$answer" = "publish v$version" ] || die "not confirmed, nothing was published."
gh release create -R "$repo" "v$version" "$out/$name.zip" "$out/$name.zip.sha256" \
  --verify-tag --title "lazyNotch $version" --notes "$notes"
# Only now: a checksum in the installer must belong to a zip that is really there.
cp "$out/install.sh" "$installer"
echo "Published. Now commit $installer and push planner, so the install command serves this version."
