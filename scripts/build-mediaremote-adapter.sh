#!/bin/bash
# Rebuilds lazynotch/lazynotch/Resources/MediaRemoteAdapter.bin and mediaremote-adapter.pl from the pinned upstream commit (BSD-3-Clause, see THIRD_PARTY.md).
set -euo pipefail
COMMIT=9e9dcbe4f05e322a35e818c256b3e960c3a74f28
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/lazynotch/lazynotch/Resources"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
git clone -q https://github.com/ungive/mediaremote-adapter.git "$WORK/src"
git -C "$WORK/src" checkout -q "$COMMIT"
cd "$WORK/src"
clang -dynamiclib -arch arm64 -arch x86_64 -fobjc-arc -fvisibility=default -mmacosx-version-min=15.0 \
  -Isrc -Iinclude -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -o "$WORK/MediaRemoteAdapter.bin" src/adapter/*.m src/private/*.m src/utility/*.m
codesign --force --sign - "$WORK/MediaRemoteAdapter.bin"
cp "$WORK/MediaRemoteAdapter.bin" "$OUT/MediaRemoteAdapter.bin"
cp bin/mediaremote-adapter.pl "$OUT/"
cp LICENSE "$ROOT/third_party/mediaremote-adapter/LICENSE"
