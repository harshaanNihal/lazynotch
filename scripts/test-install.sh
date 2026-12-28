#!/bin/bash
# Runs site/install.sh against local fake releases in temporary folders, plus the refusals of release.sh and
# build-local.sh. It never touches /Applications or a running lazyNotch. Uses build/ (building it first if needed).
# Cases that need the release certificate are reported as SKIP on a Mac without it.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
installer="$root/site/install.sh"
built="$root/build/Build/Products/Release/lazynotch.app"
T="$(mktemp -d "${TMPDIR:-/tmp}/lazynotch-test.XXXXXX")"
trap 'chmod -R u+w "$T"; rm -rf "$T"' EXIT
passed=0 failed=0 skipped=0

ok() { passed=$((passed + 1)); echo "PASS  $1"; }
bad() { failed=$((failed + 1)); echo "FAIL  $1"; [ -f "$T/out" ] && sed 's/^/      /' "$T/out"; }
skip() { skipped=$((skipped + 1)); echo "SKIP  $1 (no release certificate)"; }

for f in "$installer" "$root"/scripts/{release,build-local,test-install}.sh; do
  /bin/bash -n "$f" && ok "bash -n ${f##*/}" || bad "bash -n ${f##*/}"
done
if command -v shellcheck >/dev/null; then
  shellcheck "$installer" "$root"/scripts/{release,build-local,test-install}.sh >"$T/out" 2>&1 && ok shellcheck || bad shellcheck
else
  echo "SKIP  shellcheck (not installed)"
  skipped=$((skipped + 1))
fi

# Anything that would reach the installed app is caught here: these shell functions are inherited by every run.
export TRIPWIRE="$T/tripwire"
open() { echo "open $*" >>"$TRIPWIRE"; }
osascript() { echo "osascript $*" >>"$TRIPWIRE"; }
pgrep() { echo "pgrep $*" >>"$TRIPWIRE"; return 1; }
export -f open osascript pgrep

[ -d "$built" ] || "$root/scripts/build-local.sh" || { echo "the build failed" >&2; exit 1; }
cert="$(sed -n 's/^CERT_SHA1="\(.*\)"$/\1/p' "$installer")"
requirement="identifier \"com.lazynotch.app\" and certificate leaf = H\"$cert\""
have_cert=0
security find-identity -p codesigning | grep -qi " $cert " && have_cert=1
grep -qi "$cert" "$root/SECURITY.md" && ok "SECURITY.md names the installer's certificate" || bad "SECURITY.md certificate"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$built/Contents/Info.plist")"

sign() { codesign --force --sign "$1" "$2" >/dev/null 2>&1 || { echo "signing $2 failed" >&2; exit 1; }; }
set_version() { /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $2" "$1/Contents/Info.plist"; }
us=-
[ "$have_cert" = 1 ] && us="$cert"

# copy_app <name>: a fresh copy of the built app, to be altered. Prints its path.
copy_app() { mkdir -p "$T/apps/$1" && ditto "$built" "$T/apps/$1/lazyNotch.app" && echo "$T/apps/$1/lazyNotch.app"; }
stamp() {
  sed -e "s|^VERSION=.*|VERSION=\"$version\"|" -e "s|^SHA256=.*|SHA256=\"$2\"|" \
    -e "s|^URL=.*|URL=\"https://github.com/harshaanNihal/lazynotch/releases/download/v$version/lazynotch-$version.zip\"|" \
    "$installer" >"$1"
}
# release <name> <app>: a fake release folder with the zip and an installer stamped for it.
release() {
  mkdir -p "$T/rel/$1"
  ditto -c -k --keepParent "$2" "$T/rel/$1/lazynotch-$version.zip"
  stamp "$T/rel/$1/install.sh" "$(shasum -a 256 "$T/rel/$1/lazynotch-$version.zip" | cut -d ' ' -f 1)"
}

good="$(copy_app good)"
sign "$us" "$good"
release good "$good"
old="$(copy_app old)"; set_version "$old" 0.0.1; sign "$us" "$old"
adhoc="$(copy_app adhoc)"; sign - "$adhoc"; release adhoc "$adhoc"
tampered="$(copy_app tampered)"; echo x >>"$tampered/Contents/Resources/lazynotch-hook.sh"; release tampered "$tampered"
other="$(security find-identity -p codesigning | awk -v ours="$cert" 'tolower($2) != ours && /"/ { print $2; exit }')"
if [ -n "$other" ]; then foreign="$(copy_app other)"; sign "$other" "$foreign"; release other "$foreign"; fi
wrongver="$(copy_app wrongver)"; set_version "$wrongver" 9.9.9; sign "$us" "$wrongver"; release wrongver "$wrongver"

# The codesign command of the installer, on each copy: it must accept ours and only ours.
expect_codesign() { # <label> <app> <accept|reject>
  local got=accept
  codesign --verify --deep --strict -R="$requirement" "$2" >"$T/out" 2>&1 || got=reject
  [ "$got" = "$3" ] && ok "codesign ${3}s $1" || bad "codesign ${3}s $1"
}
if [ "$have_cert" = 1 ]; then expect_codesign "the release build" "$good" accept; else skip "codesign accepts the release build"; fi
expect_codesign "an ad-hoc signed copy" "$adhoc" reject
expect_codesign "a changed file" "$tampered" reject
if [ -n "$other" ]; then expect_codesign "another certificate" "$foreign" reject; else skip "codesign rejects another certificate"; fi

n=0
new_case() { # [old]  -> sets $dir; with "old", installs the old app there
  n=$((n + 1)); dir="$T/c/$n/apps"; mkdir -p "$dir" "$T/c/$n/tmp"; : >"$TRIPWIRE"
  if [ "${1:-}" = old ]; then ditto "$old" "$dir/lazyNotch.app"; fi
}
# run <installer> [shell code that fakes this Mac]; SOURCE defaults to the installer's own folder.
run() {
  { sed '$d' "$1"; printf '%s\n' "${2:-}"; echo 'main "$@"'; } >"$T/c/$n/install.sh"
  LAZYNOTCH_INSTALL_DIR="$dir" LAZYNOTCH_SOURCE_DIR="${SOURCE-${1%/*}}" TMPDIR="$T/c/$n/tmp" \
    /bin/bash "$T/c/$n/install.sh" >"$T/out" 2>&1
}
same() { diff -r "$1" "$dir/lazyNotch.app" >/dev/null 2>&1; }
clean() { [ "$(ls -A "$dir")" = lazyNotch.app ] && [ -z "$(ls -A "$T/c/$n/tmp")" ]; }

# fails <label> <release> <expected message> [fake]: exit non-zero, old app byte for byte intact, nothing left behind.
fails() {
  new_case old
  if ! run "$T/rel/$2/install.sh" "${4:-}" && grep -q "$3" "$T/out" && same "$old" && clean && [ ! -s "$TRIPWIRE" ]
  then ok "$1"; else bad "$1"; fi
}

fails "wrong signature (ad hoc)" adhoc "signature is not lazyNotch's"
fails "tampered file" tampered "signature is not lazyNotch's"
if [ -n "$other" ]; then fails "wrong signature (other certificate)" other "signature is not lazyNotch's"; else skip "other certificate"; fi
stamp "$T/rel/good/badsum.sh" 0000
SOURCE="$T/rel/good"
new_case old
if ! run "$T/rel/good/badsum.sh" && grep -q "does not match its checksum" "$T/out" && same "$old" && clean
then ok "wrong checksum"; else bad "wrong checksum"; fi
SOURCE="$T/nowhere" fails "missing file" good "is not in"
SOURCE="" fails "no network" good "download failed" 'curl() { return 6; }'
unset SOURCE
fails "Intel Mac" good "Apple silicon" 'sysctl() { return 1; }'
fails "old macOS" good "needs macOS 15" 'sw_vers() { echo 14.7.1; }'
fails "no Command Line Tools" good "xcode-select --install" 'xcode-select() { return 2; }'

new_case old
chmod 555 "$dir"
if ! run "$T/rel/good/install.sh" && grep -q "cannot write" "$T/out" && same "$old" && clean
then ok "app folder not writable"; else bad "app folder not writable"; fi
chmod 755 "$dir"

new_case old
if ! run "$installer" && grep -q "no release to download" "$T/out" && same "$old" && clean && grep -q '^VERSION=""' "$installer"
then ok "placeholder version"
elif ! grep -q '^VERSION=""' "$installer"; then echo "SKIP  placeholder version (install.sh is stamped)"; skipped=$((skipped + 1))
else bad "placeholder version"; fi

new_case old
size=$(wc -l <"$T/rel/good/install.sh")
for lines in $((size / 2)) $((size - 1)); do
  head -n "$lines" "$T/rel/good/install.sh" | LAZYNOTCH_INSTALL_DIR="$dir" LAZYNOTCH_SOURCE_DIR="$T/rel/good" /bin/bash >"$T/out" 2>&1
done
if same "$old" && clean; then ok "cut-off download of the script runs nothing"; else bad "cut-off download of the script"; fi

# The rest needs an app that passes the signature check.
if [ "$have_cert" = 1 ]; then
  fails "version inside the app differs" wrongver "different version"
  fails "copy to the app folder fails" good "could not copy" \
    'ditto() { case "$*" in *lazyNotch-new-*) mkdir "${!#}"; return 1 ;; esac; command ditto "$@"; }'
  # The signal lands after the old app has been moved aside (that mv succeeds) and before the new one is renamed in.
  for signal in INT TERM; do
    new_case old
    run "$T/rel/good/install.sh" "mv() { command mv \"\$@\" || return; case \"\$2\" in *lazyNotch-old-*) echo aside >'$T/aside'; kill -$signal \$\$ ;; esac; }"
    status=$?
    if [ "$status" = 130 ] && [ -f "$T/aside" ] && grep -q "previous lazyNotch is back" "$T/out" && same "$old" && clean
    then ok "SIG$signal between the two renames"; else bad "SIG$signal between the two renames (exit $status)"; fi
    rm -f "$T/aside"
  done
  fails "rename of the new app fails" good "could not put the new app" \
    'mv() { case "$1" in *lazyNotch-new-*) return 1 ;; esac; command mv "$@"; }'
  fails "running app does not quit" good "did not quit" \
    'is_real_install() { true; }; is_running() { true; }; ask_quit() { :; }; sleep() { :; }'

  # With no app there, a number in the folder's name must not pass for an installed version.
  new_case
  dir="$(mktemp -d "${TMPDIR:-/tmp}/lazynotch-test.999XXXXXX")"
  if run "$T/rel/good/install.sh" && same "$good" && clean
  then ok "fresh install into a folder with a number in its name"; else bad "fresh install into a folder with a number in its name"; fi
  rm -rf "${dir:?}"

  # A newer copy is never replaced, whoever signed it.
  newer="$(copy_app newer)"; set_version "$newer" 9.9.9; sign - "$newer"
  for app in "$newer" "$wrongver"; do
    new_case
    ditto "$app" "$dir/lazyNotch.app"
    if ! run "$T/rel/good/install.sh" && grep -q "a newer lazyNotch (9.9.9)" "$T/out" && same "$app" && clean
    then ok "newer copy kept (${app#"$T/apps/"})"; else bad "newer copy (${app#"$T/apps/"})"; fi
  done
  new_case
  ditto "$adhoc" "$dir/lazyNotch.app"
  if run "$T/rel/good/install.sh" && grep -q "from another source" "$T/out" && same "$good" && clean
  then ok "same version from another source is replaced, and said so"; else bad "copy from another source"; fi

  new_case old
  sleep 30 & holder=$!
  disown "$holder"
  mkdir "$dir/.lazyNotch-lock" && : >"$dir/.lazyNotch-lock/$holder"
  if ! run "$T/rel/good/install.sh" && grep -q "another install is running" "$T/out" && same "$old" &&
    [ -e "$dir/.lazyNotch-lock/$holder" ]
  then ok "a running install holds the lock"; else bad "lock held"; fi
  kill "$holder"

  # A dead process's lock and a half-made copy from a killed run.
  new_case old
  mkdir -p "$dir/.lazyNotch-lock" "$dir/.lazyNotch-new-1/junk" && : >"$dir/.lazyNotch-lock/999999"
  if run "$T/rel/good/install.sh" && ! grep -q "another source" "$T/out" && same "$good" && clean
  then ok "stale lock and leftover copy are cleared"; else bad "stale lock"; fi

  fails "copy in the app folder is damaged" good "failed the signature check" \
    'ditto() { command ditto "$@" || return; case "$*" in *lazyNotch-new-*) echo x >>"${!#}/Contents/Resources/lazynotch-hook.sh" ;; esac; }'

  # kill -9 between the two renames: the next run puts the old app back, and finishes the job if it can.
  killed='mv() { command mv "$@" || return; case "$2" in *lazyNotch-old-*) kill -9 $$ ;; esac; }'
  for next in "download works" "download fails"; do
    new_case old
    { run "$T/rel/good/install.sh" "$killed"; } 2>/dev/null
    [ ! -e "$dir/lazyNotch.app" ] || bad "kill -9 did not land between the renames"
    # A killed run cannot remove its temporary folder; that one is the system's to clear.
    mv "${T:?}/c/${n:?}/tmp" "$T/c/$n/killed-tmp" && mkdir "$T/c/$n/tmp"
    if [ "$next" = "download works" ]; then
      run "$T/rel/good/install.sh" && grep -q "Put back" "$T/out" && same "$good" && clean
    else
      ! SOURCE="$T/nowhere" run "$T/rel/good/install.sh" && grep -q "Put back" "$T/out" && same "$old" && clean
    fi && ok "after kill -9 mid-swap, $next" || bad "after kill -9, $next"
  done

  new_case
  if run "$T/rel/good/install.sh" && same "$good" && clean && [ ! -s "$TRIPWIRE" ]
  then ok "fresh install"; else bad "fresh install"; fi

  # The untouched script, piped to bash as curl would.
  new_case old
  if LAZYNOTCH_INSTALL_DIR="$dir" LAZYNOTCH_SOURCE_DIR="$T/rel/good" TMPDIR="$T/c/$n/tmp" \
    /bin/bash <"$T/rel/good/install.sh" >"$T/out" 2>&1 && same "$good" && clean && [ ! -s "$TRIPWIRE" ]
  then ok "update (piped to bash)"; else bad "update (piped to bash)"; fi

  : >"$T/c/$n/marker"
  if SOURCE="$T/nowhere" run "$T/rel/good/install.sh" && grep -q "already up to date" "$T/out" && same "$good" && clean &&
    [ -z "$(find "$dir" -mindepth 1 -newer "$T/c/$n/marker")" ]
  then ok "already current: nothing downloaded or changed"; else bad "already current"; fi

  new_case old
  cp "$T/rel/good/lazynotch-$version.zip" "$T/served.zip"
  if SOURCE="" run "$T/rel/good/install.sh" "curl() { echo \"\$*\" >'$T/curl'; while [ \"\$1\" != -o ]; do shift; done; cp '$T/served.zip' \"\$2\"; }" &&
    same "$good" && clean && grep -q -- "--proto =https .*https://github.com/harshaanNihal/lazynotch/releases/download/v$version/" "$T/curl"
  then ok "download path asks GitHub over https"; else bad "download path"; fi

  new_case old
  if run "$T/rel/good/install.sh" 'is_real_install() { true; }; ask_quit() { echo quit >>"$TRIPWIRE"; }
is_running() { ! grep -q quit "$TRIPWIRE"; }' && same "$good" && clean && [ "$(cat "$TRIPWIRE")" = "quit
open -a $dir/lazyNotch.app" ]
  then ok "running app is quit, replaced and opened"; else bad "quit and reopen"; fi

  new_case old
  if ! run "$T/rel/good/install.sh" 'is_real_install() { true; }; ask_quit() { echo quit >>"$TRIPWIRE"; }
is_running() { ! grep -q quit "$TRIPWIRE"; }
mv() { case "$1" in *lazyNotch-new-*) return 1 ;; esac; command mv "$@"; }' && same "$old" && clean &&
    grep -q "^open -a $dir/lazyNotch.app" "$TRIPWIRE"
  then ok "failure after quitting reopens the old app"; else bad "reopen after failure"; fi

  # The real is_running against stand-in processes: only one started from the target folder counts.
  for where in elsewhere target; do
    new_case old
    path="$dir/lazyNotch.app/Contents/MacOS/lazynotch"
    [ "$where" = target ] || path="$T/c/$n/build/lazynotch.app/Contents/MacOS/lazynotch"
    (exec -a "$path" sleep 30) &
    decoy=$!
    disown "$decoy"
    sleep 0.3
    run "$T/rel/good/install.sh" "unset -f pgrep; is_real_install() { true; }; ask_quit() { echo quit >>\"\$TRIPWIRE\"; kill $decoy; }"
    status=$?
    kill "$decoy" 2>/dev/null
    asked=elsewhere
    grep -q '^quit' "$TRIPWIRE" && asked=target
    if [ "$status" = 0 ] && [ "$asked" = "$where" ] && same "$good"
    then ok "running copy in $where folder: quit asked only for the target"; else bad "running copy, $where"; fi
  done
else
  for label in "fresh install" "update" "already current" "download path" "version inside the app" "interrupted halfway" "quit cases"; do
    skip "$label"
  done
fi

# release.sh refusals, in a throwaway repository with a gh that must never be called.
fake="$T/fake" && mkdir -p "$fake/scripts" "$fake/site" "$fake/lazynotch/lazynotch.xcodeproj" "$T/bin"
cp "$root/scripts/release.sh" "$root/scripts/build-local.sh" "$fake/scripts/"
sed 's/^CERT_SHA1=.*/CERT_SHA1="0000000000000000000000000000000000000000"/' "$installer" >"$fake/site/install.sh"
echo "MARKETING_VERSION = 1.0.0;" >"$fake/lazynotch/lazynotch.xcodeproj/project.pbxproj"
echo build/ >"$fake/.gitignore"
printf '#!/bin/sh\necho called >>"%s"\n' "$T/gh-called" >"$T/bin/gh" && chmod +x "$T/bin/gh"
g() { git -C "$fake" -c user.name=test -c user.email=test@invalid -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
g init -q -b planner && g add . && g commit -qm one

refuses() { # <label> <expected message> <release.sh options...>
  local label="$1" message="$2"; shift 2
  if ! PATH="$T/bin:$PATH" "$fake/scripts/release.sh" "$@" >"$T/out" 2>&1 </dev/null && grep -q "$message" "$T/out" &&
    [ ! -e "$T/gh-called" ] && [ ! -e "$fake/build" ]
  then ok "release refuses $label"; else bad "release refuses $label"; fi
}
refuses "an untagged HEAD" "not tagged v1.0.0"
refuses "--publish on an untagged HEAD" "not tagged v1.0.0" --publish
g tag v1.0.0
refuses "a missing certificate" "never signed ad hoc"
refuses "--publish without the certificate" "never signed ad hoc" --publish
refuses "a missing certificate in a dry run" "never signed ad hoc" --dry-run
refuses "--dry-run with --publish" "cannot be published" --dry-run --publish
g checkout -qb side
refuses "another branch" "from the planner branch"
g checkout -q planner
echo x >"$fake/stray"
refuses "a dirty tree" "uncommitted changes" --publish
rm "$fake/stray"
echo "# edited" >>"$fake/site/install.sh"
refuses "an edited installer" "uncommitted changes"
g checkout -q site/install.sh
sed -i '' 's/1\.0\.0/1.0/' "$fake/lazynotch/lazynotch.xcodeproj/project.pbxproj"
refuses "a two-part version" "three-part" --dry-run
g checkout -q lazynotch

# Past the local checks: stand-ins for the keychain list, the tag on GitHub and gh. Nothing here can reach GitHub,
# and no confirmation is ever typed.
mkdir -p "$T/pub"
printf '#!/bin/sh\n[ "$1" = ls-remote ] || exec /usr/bin/git "$@"\nprintf "%%s\\tref\\n" "$(/usr/bin/git rev-parse HEAD)"\n' >"$T/pub/git"
printf '#!/bin/sh\necho "$*" >>"%s"\n[ "$2" = view ] && [ -e "%s" ]\n' "$T/gh-log" "$T/exists" >"$T/pub/gh"
printf '#!/bin/sh\necho "  1) 0000000000000000000000000000000000000000 \\"x\\""\n' >"$T/pub/security"
chmod +x "$T/pub/git" "$T/pub/gh" "$T/pub/security"
publish_run() { PATH="$T/pub:$PATH" "$fake/scripts/release.sh" "$@" >"$T/out" 2>&1 </dev/null; }
untouched() { git -C "$fake" diff --quiet -- site/install.sh && ! grep -q "release create" "$T/gh-log" 2>/dev/null; }

: >"$T/exists"
if ! publish_run --publish && grep -q "already exists" "$T/out" && untouched && [ ! -e "$fake/build" ]
then ok "release refuses --publish when the release exists"; else bad "existing release"; fi
# The real keychain list from here on.
mv "${T:?}/exists" "$T/exists.off" && mv "${T:?}/pub/security" "$T/security.off"

if [ "$have_cert" = 1 ]; then
  cp "$installer" "$fake/site/install.sh"
  cp "$root/LICENSE" "$root/THIRD_PARTY.md" "$fake/"
  for f in docs/third-party-licenses.md third_party/mediaremote-adapter/LICENSE third_party/pierre-trees/LICENSE.md \
    third_party/pierre-trees/NOTICE.md lazynotch/lazynotch/Extensions/Mascots/CREDITS.md lazynotch/lazynotch/lazynotch.entitlements; do
    mkdir -p "$fake/${f%/*}" && cp "$root/$f" "$fake/$f"
  done
  # Stands in for the build.
  printf '#!/bin/sh\nmkdir -p build/Build/Products/Release && ditto "%s" build/Build/Products/Release/lazynotch.app\n' \
    "$good" >"$fake/scripts/build-local.sh"
  echo "MARKETING_VERSION = $version;" >"$fake/lazynotch/lazynotch.xcodeproj/project.pbxproj"
  g add . && g commit -qm two && g tag -f "v$version" >/dev/null
  if publish_run && grep -q "install.sh is unchanged" "$T/out" && untouched &&
    grep -q "^VERSION=\"$version\"" "$fake/build/release/install.sh"
  then ok "packaging alone leaves site/install.sh alone"; else bad "packaging alone"; fi
  if ! publish_run --publish && grep -q "not confirmed" "$T/out" && untouched
  then ok "declined --publish leaves site/install.sh alone"; else bad "declined publish"; fi
else
  skip "packaging and declined publish"
fi
cp "$root/scripts/build-local.sh" "$fake/scripts/"

# build-local.sh messages, with a fake xcodebuild.
xcodebuild_says() { printf '#!/bin/sh\n[ "$1" = -version ] && { %s; }\necho "$@" >"%s"\nexit 1\n' "$1" "$T/xcargs" >"$T/bin/xcodebuild"; chmod +x "$T/bin/xcodebuild"; }
build_says() { # <label> <expected message>
  if ! PATH="$T/bin:$PATH" "$fake/scripts/build-local.sh" >"$T/out" 2>&1 && grep -q "$2" "$T/out"
  then ok "$1"; else bad "$1"; fi
}
xcodebuild_says "exit 1"; build_says "build without Xcode" "Xcode is missing"
xcodebuild_says "echo Xcode 27.2; exit 0"; build_says "build with old Xcode" "too old"
printf '#!/bin/sh\n[ "$1" = find-identity ] || exit 44\necho "  1) BBBB \\"lazyNotch test\\""\necho "  2) AAAA \\"lazyNotch\\" (CSSMERR_TP_NOT_TRUSTED)"\n' >"$T/bin/security"
chmod +x "$T/bin/security"
mv "${fake:?}/.git" "$T/fake-git"
xcodebuild_says "echo Xcode 27.10; exit 0"; build_says "build from a source archive starts" "build failed"
grep -q "CURRENT_PROJECT_VERSION=0 " "$T/xcargs" && ok "source archive gets build number 0" || bad "build number 0"
grep -q "CODE_SIGN_IDENTITY=AAAA " "$T/xcargs" && ok 'build prefers the identity named exactly "lazyNotch"' || bad "identity choice"

echo
echo "$passed passed, $failed failed, $skipped skipped"
[ "$failed" = 0 ]
