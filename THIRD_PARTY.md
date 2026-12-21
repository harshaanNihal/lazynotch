# Third-party code

## mediaremote-adapter

- What: `lazynotch/lazynotch/Resources/` holds `mediaremote-adapter.pl` and `MediaRemoteAdapter.bin`, a universal (arm64, x86_64) build of the adapter's helper library (it is named `.bin` because Xcode flattens resources and would otherwise try to link a framework; at run time the app symlinks it as `MediaRemoteAdapter.framework/MediaRemoteAdapter` in its cache folder, which is the layout the script expects). lazyNotch runs the script under `/usr/bin/perl`, which keeps Apple's MediaRemote entitlement, to read and control system-wide Now Playing on macOS 15.4 and later.
- Author: Jonas van den Berg and contributors, https://github.com/ungive/mediaremote-adapter
- Version: commit `9e9dcbe4f05e322a35e818c256b3e960c3a74f28`, built unmodified by `scripts/build-mediaremote-adapter.sh`.
- Licence: BSD 3-Clause (compatible with this app's GPL-3.0). Full text in `third_party/mediaremote-adapter/LICENSE`; the licence notice must stay with redistributed copies.
