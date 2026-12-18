#!/bin/bash
# Build this fork for this Mac only, no Apple developer account needed. Signs with the self-signed
# "Notchfly Local Dev" (or the older "NotchDeck Local Dev") identity when the login keychain has one, so macOS permissions (Calendar,
# Reminders, Keychain) survive rebuilds; falls back to ad-hoc, which resets them every build.
# Hardened runtime is off because an ad-hoc signed app can't load the embedded Sparkle
# framework under library validation; it only matters for notarized distribution.
#
#   scripts/build-local.sh            build into build/
#   scripts/build-local.sh --install  also replace /Applications/Notchfly.app (removing the old NotchDeck.app) and relaunch
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/build/Build/Products/Release/notchi.app"
identity=-
# The build number is the commit count, so every new build installs with a higher number and nothing is committed to bump it.
build_number="$(git -C "$root" rev-list --count HEAD)"
# Existing keychain certs keep the old name; permissions are tied to the signing identity.
for name in "Notchfly Local Dev" "NotchDeck Local Dev"; do
  if security find-certificate -c "$name" >/dev/null 2>&1; then identity="$name"; break; fi
done

xcodebuild -project "$root/notchi/notchi.xcodeproj" -scheme notchi -configuration Release \
  -derivedDataPath "$root/build" \
  CODE_SIGN_IDENTITY="$identity" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO \
  CURRENT_PROJECT_VERSION="$build_number" \
  build > "$root/build.log" 2>&1 || { grep -E "error:" "$root/build.log" | head -20; echo "build failed, see build.log" >&2; exit 1; }
codesign --verify --deep --strict "$app"
echo "built $app (signed: $identity)"

[ "${1:-}" = --install ] || exit 0
osascript -e 'tell application id "com.ruban.notchi" to quit' 2>/dev/null || true
while pgrep -f "/Applications/(Notchi|NotchDeck|Notchfly).app/Contents/MacOS" >/dev/null; do sleep 0.5; done
# Replace any previous install, then drop the old names (installed as Notchi.app, then NotchDeck.app, before Notchfly).
rm -rf /Applications/Notchfly.app
ditto "$app" /Applications/Notchfly.app
rm -rf /Applications/Notchi.app /Applications/NotchDeck.app
# Notchfly hooks the Claude profile named by CLAUDE_CONFIG_DIR; pass it on only when the caller set one.
if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
  open --env CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" -a /Applications/Notchfly.app
else
  open -a /Applications/Notchfly.app
fi
echo "installed and launched /Applications/Notchfly.app"
