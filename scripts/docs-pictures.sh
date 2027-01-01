#!/bin/bash
# Draws the docs' panel pictures, and the ones on the app's own Extensions page, with sample data. Nothing shows on the
# screen and the installed app keeps running. Usage: scripts/docs-pictures.sh
# The Extensions picture shows one of the app's own, so run it twice when those change.
# The closed notch, the small player and the edge glow are not drawn here; scripts/shots.sh captures those.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$(mktemp -d "${TMPDIR:-/tmp}/lazynotch-docs.XXXXXX")"
trap 'rm -rf "$out"' EXIT
export TEST_RUNNER_NOTCHFLY_CARD_PREVIEWS="$out" TEST_RUNNER_NOTCHDECK_CAPTURE=1 TEST_RUNNER_NOTCHFLY_TOUR_DOCS=1
export TEST_RUNNER_NOTCHDECK_USAGE_TAB=claude TEST_RUNNER_NOTCHDECK_MEDIA_SAMPLE=1 TEST_RUNNER_NOTCHFLY_TOUR_SIZES=expanded,normal
export TEST_RUNNER_NOTCHFLY_TOUR_PAGES=fleet,permission,usage,day-today,media,dispatch,rewrite,clips,shelf,tools,settings-general,settings-extensions,settings-themes,settings-ext-phone,voice-typing,voice-agent
xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/test/DerivedData CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -only-testing:Tests/CardLayoutRenderTests/testPageTour > build/docs-pictures.log 2>&1 || { tail -20 build/docs-pictures.log; exit 1; }

img=docs-site/public/img
assets=lazynotch/lazynotch/Assets.xcassets/Extensions
while read -r page name; do cp "$out/night-expanded-$page.png" "$img/$name.png"; done <<'NAMES'
fleet fleet
permission permission
usage usage
day-today day
media music
dispatch dispatch
rewrite rewrite
clips screens
shelf shelf
tools tools
settings-general settings-general
settings-extensions settings-extensions
settings-themes settings-themes
settings-ext-phone phone
NAMES
cp "$out/voice-typing.png" "$out/voice-agent.png" "$img/"
# The mascots: the Fleet page under its tabs.
sips -c 430 1160 --cropOffset 146 0 "$out/night-expanded-fleet.png" --out "$img/mascots.png" >/dev/null
# The app's own: the top of each page's first card at the Normal size.
while read -r page name; do
  sips -c 336 756 --cropOffset 148 24 -s format jpeg -s formatOptions 85 "$out/night-normal-$page.png" --out "$assets/ext-$name.imageset/$name.jpg" >/dev/null
done <<'NAMES'
day-today day
media music
clips screens
rewrite rewrite
dispatch dispatch
usage usage
NAMES
echo "Drew $img and $assets. Look at every one before committing."
