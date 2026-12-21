#!/usr/bin/env bash
# Renders every theme pack's gallery card, ink sheet and closed-notch preview offscreen to PNGs.
# Usage: scripts/theme-previews.sh [label] [output-dir]   (label defaults to "current")
# The output dir defaults to docs/research/2026-12-18-themes/previews/<label> in the main checkout when that folder
# exists, else build/theme-previews/<label> in this checkout.
set -euo pipefail
cd "$(dirname "$0")/.."
label="${1:-current}"
main="$(git worktree list --porcelain | awk 'NR==1{print $2}')"
if [ -n "${2:-}" ]; then
  out="$2"
elif [ -d "$main/docs/research/2026-12-18-themes" ]; then
  out="$main/docs/research/2026-12-18-themes/previews/$label"
else
  out="$PWD/build/theme-previews/$label"
fi
mkdir -p "$out"
TEST_RUNNER_NOTCHFLY_THEME_PREVIEWS="$out" xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -only-testing:Tests/ThemePreviewRenderTests 2>&1 | grep -E " error:|TEST (SUCC|FAIL)|' failed" | tail
echo "$out"
