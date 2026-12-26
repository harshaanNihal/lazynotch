#!/bin/bash
# Build this fork for this Mac only, no Apple developer account needed. Signs with the self-signed "lazyNotch"
# (the release certificate), "Notchfly Local Dev" or the older "NotchDeck Local Dev" identity when the login keychain has one, so macOS permissions (Calendar,
# Reminders, Keychain) survive rebuilds; falls back to ad-hoc, which resets them every build.
# Hardened runtime is off; it only matters for notarized distribution.
#
#   scripts/build-local.sh            build into build/
#   scripts/build-local.sh --install  also replace /Applications/lazyNotch.app (removing the app under its older names) and relaunch
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/build/Build/Products/Release/lazynotch.app"
identity=-
xcode="$(xcodebuild -version 2>/dev/null | awk '/^Xcode/ { print $2 }' || true)"
if [ -z "$xcode" ]; then
  echo "Xcode is missing. Install Xcode 27.3 or later, open it once, then run: sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi
IFS=. read -r major minor _ <<< "$xcode"
if [ "$major" -lt 27 ] || { [ "$major" -eq 27 ] && [ "${minor:-0}" -lt 3 ]; }; then
  echo "Xcode $xcode is too old. lazyNotch needs Xcode 27.3 or later to build." >&2
  exit 1
fi
# The build number is the commit count, so every new build installs with a higher number and nothing is committed to bump it.
# GitHub's source archive has no history, so it builds as number 0.
build_number=0
if [ -e "$root/.git" ]; then
  build_number="$(git -C "$root" rev-list --count HEAD)" ||
    { echo "git is missing or cannot read this checkout. Run: xcode-select --install" >&2; exit 1; }
fi
# Existing keychain certs keep the old name; permissions are tied to the signing identity.
for name in "Notchfly Local Dev" "NotchDeck Local Dev"; do
  if security find-certificate -c "$name" >/dev/null 2>&1; then identity="$name"; break; fi
done
# "lazyNotch" comes first, matched by its exact name: -c above would also take any name that merely contains it.
release_identity="$(security find-identity -p codesigning 2>/dev/null | awk -F '"' '$2 == "lazyNotch" { split($1, f, " "); print f[2]; exit }' || true)"
identity="${release_identity:-$identity}"

xcodebuild -project "$root/lazynotch/lazynotch.xcodeproj" -scheme lazynotch -configuration Release \
  -derivedDataPath "$root/build" \
  CODE_SIGN_IDENTITY="$identity" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO \
  CURRENT_PROJECT_VERSION="$build_number" \
  build > "$root/build.log" 2>&1 || { grep -E "error:" "$root/build.log" | head -20 || true; echo "build failed, see build.log" >&2; exit 1; }
codesign --verify --deep --strict "$app"
echo "built $app (signed: $identity)"

[ "${1:-}" = --install ] || exit 0
osascript -e 'tell application id "com.lazynotch.app" to quit' 2>/dev/null || true
while pgrep -f "/Applications/lazyNotch.app/Contents/MacOS" >/dev/null; do sleep 0.5; done
# Replace any previous install.
rm -rf /Applications/lazyNotch.app
ditto "$app" /Applications/lazyNotch.app
# lazyNotch hooks the Claude profile named by CLAUDE_CONFIG_DIR; pass it on only when the caller set one.
if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
  open --env CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" -a /Applications/lazyNotch.app
else
  open -a /Applications/lazyNotch.app
fi
echo "installed and launched /Applications/lazyNotch.app"
