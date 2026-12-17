#!/usr/bin/env bash
# Renders every theme pack's gallery card and closed-notch preview offscreen to PNGs.
# Usage: scripts/theme-previews.sh [label]   (default "current")
set -euo pipefail
cd "$(dirname "$0")/.."
label="${1:-current}"
out="/Users/you/workspace/notchi/docs/research/2026-12-18-themes/previews/$label"
mkdir -p "$out"
TEST_RUNNER_NOTCHFLY_THEME_PREVIEWS="$out" xcodebuild test -project notchi/notchi.xcodeproj -scheme notchi \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -only-testing:Tests/ThemePreviewRenderTests 2>&1 | grep -E " error:|TEST (SUCC|FAIL)|' failed" | tail
echo "$out"
