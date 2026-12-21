#!/usr/bin/env bash
# Scaffolds a new plug-and-play theme pack: one Swift file in Extensions/Themes/, one line in ThemePacks.swift,
# and its ThemeExtension entry (without it the pack never shows in the gallery).
# Usage: scripts/new-theme.sh [--dry-run] <id> "<Display Name>" <dark|light>
set -euo pipefail

usage() {
  echo "Usage: scripts/new-theme.sh [--dry-run] <id> \"<Display Name>\" <dark|light>" >&2
  exit 2
}

dry_run=0
if [[ "${1:-}" == "--dry-run" ]]; then
  dry_run=1
  shift
fi

[[ $# -eq 3 ]] || usage

id="$1"
display_name="$2"
mode="$3"

if [[ ! "$id" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ ]]; then
  echo "error: id '$id' must be lowercase kebab-case (e.g. 'acid-rain' or 'moss')." >&2
  exit 1
fi

if [[ -z "${display_name// }" ]]; then
  echo "error: display name must not be empty." >&2
  exit 1
fi

if [[ "$mode" != "dark" && "$mode" != "light" ]]; then
  echo "error: mode '$mode' must be 'dark' or 'light'." >&2
  exit 1
fi

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
packs_dir="$repo_root/lazynotch/lazynotch/Extensions/Themes"
core_packs_dir="$repo_root/lazynotch/lazynotch/Theme/Packs"
registry_file="$repo_root/lazynotch/lazynotch/Theme/ThemePacks.swift"
ext_file="$repo_root/lazynotch/lazynotch/Extensions/Host/ThemeExtension.swift"

if [[ ! -d "$packs_dir" || ! -f "$registry_file" || ! -f "$ext_file" ]]; then
  echo "error: could not locate theme directories under $repo_root." >&2
  exit 1
fi

# Derive camelCase and PascalCase Swift identifiers from kebab-case id.
camel_name="$(python3 - "$id" <<'PY'
import sys
parts = sys.argv[1].split("-")
print(parts[0] + "".join(p.capitalize() for p in parts[1:]))
PY
)"
pascal_name="$(python3 - "$id" <<'PY'
import sys
print("".join(p.capitalize() for p in sys.argv[1].split("-")))
PY
)"

pack_file="$packs_dir/ThemePack+${pascal_name}.swift"
rel_pack_file="lazynotch/lazynotch/Extensions/Themes/ThemePack+${pascal_name}.swift"
rel_registry_file="lazynotch/lazynotch/Theme/ThemePacks.swift"
registry_line="        .${camel_name},"
ext_line="        ThemeExtension(id: \"${id}\", packIds: [\"${id}\"]),"
rel_ext_file="lazynotch/lazynotch/Extensions/Host/ThemeExtension.swift"

# Guard against overwriting an existing pack file (case-insensitive check for macOS APFS).
if [[ -e "$pack_file" ]]; then
  echo "error: pack file already exists: $rel_pack_file" >&2
  exit 1
fi
existing_ci="$(find "$packs_dir" "$core_packs_dir" -maxdepth 1 -iname "ThemePack+${pascal_name}.swift" -print -quit)"
if [[ -n "$existing_ci" ]]; then
  echo "error: pack file collides (case-insensitive) with: ${existing_ci#$repo_root/}" >&2
  exit 1
fi

# Guard against colliding with any existing pack id, alias, or registry entry.
if ! python3 - "$packs_dir" "$registry_file" "$id" "$camel_name" "$ext_file" <<'PY'
import pathlib, re, sys

packs_dir = pathlib.Path(sys.argv[1])
registry = pathlib.Path(sys.argv[2]).read_text(encoding="utf-8")
new_id = sys.argv[3].lower()
new_static = sys.argv[4].lower()

for f in sorted(packs_dir.glob("ThemePack+*.swift")):
    text = f.read_text(encoding="utf-8")
    for m in re.finditer(r'ThemePack\(\s*id:\s*"([^"]+)"', text):
        if m.group(1).lower() == new_id:
            print(f"error: id '{new_id}' already used in {f.name}", file=sys.stderr)
            sys.exit(1)
    for m in re.finditer(r'aliases:\s*\[([^\]]*)\]', text):
        for a in re.findall(r'"([^"]+)"', m.group(1)):
            if a.lower() == new_id:
                print(f"error: id '{new_id}' collides with alias '{a}' in {f.name}", file=sys.stderr)
                sys.exit(1)
    for m in re.finditer(r'static let (\w+): ThemePack\b', text):
        if m.group(1).lower() == new_static:
            print(f"error: static name '{new_static}' collides with '{m.group(1)}' in {f.name}", file=sys.stderr)
            sys.exit(1)

m_reg = re.search(r'static let allPacks:\s*\[ThemePack\]\s*=\s*\[(.*?)\n    \]', registry, re.S)
if not m_reg:
    print("error: could not find ThemePack.allPacks array in ThemePacks.swift", file=sys.stderr)
    sys.exit(1)
for entry in re.findall(r'^\s*\.([A-Za-z0-9_]+)\s*,', m_reg.group(1), re.M):
    if entry.lower() == new_static:
        print(f"error: registry entry '.{entry}' already exists in ThemePacks.swift", file=sys.stderr)
        sys.exit(1)

extensions = pathlib.Path(sys.argv[5]).read_text(encoding="utf-8")
for ext_id in re.findall(r'ThemeExtension\(id:\s*"([^"]+)"', extensions):
    if ext_id.lower() == new_id:
        print(f"error: id '{new_id}' already used by a theme extension in ThemeExtension.swift", file=sys.stderr)
        sys.exit(1)
PY
then
  exit 1
fi

accent_label="Green"
moments_label="${display_name} · quiet"
escaped_display_name="$(python3 - "$display_name" <<'PY'
import sys
s = sys.argv[1].replace("\\", "\\\\").replace('"', '\\"')
print(s)
PY
)"
escaped_moments_label="$(python3 - "$moments_label" <<'PY'
import sys
s = sys.argv[1].replace("\\", "\\\\").replace('"', '\\"')
print(s)
PY
)"

if [[ "$mode" == "dark" ]]; then
  palette_block="$(cat <<'SWIFT'
        let palette = ThemePalette.dark(
            ground: hex(4, 16, 10),             // #04100A
            well: hex(12, 33, 22),              // #0C2116
            inkPrimary: hex(196, 255, 218),     // #C4FFDA
            inkSecondary: hex(134, 214, 167),   // #86D6A7
            inkDim: hex(76, 143, 107),          // #4C8F6B, shapes: 3:1+ on ground
            inkDimText: hex(104, 184, 138),     // #68B88A, small text: 4.5:1+ on ground and well
            slateDeep: hex(55, 105, 77),        // #37694D, 3:1+ on ground and black
            alive: hex(61, 245, 160),           // #3DF5A0, 152° (clear of amber, providers, and fault)
            fault: hex(255, 100, 100)           // #FF6464, red, holds 4.5:1 on Increase Contrast well
        )
SWIFT
)"
  color_scheme_line="colorScheme: nil,"
  corner_style=".square"
else
  palette_block="$(cat <<'SWIFT'
        let palette = ThemePalette.light(
            ground: hex(236, 241, 244),         // #ECF1F4
            well: hex(222, 230, 235),           // #DEE6EB
            inkPrimary: hex(20, 29, 38),        // #141D26
            inkSecondary: hex(64, 78, 92),      // #404E5C
            inkDim: hex(92, 109, 125),          // #5C6D7D, shapes: 3:1+ on ground
            inkDimText: hex(80, 96, 112),       // #506070, small text: 4.5:1+ on ground and well
            slateDeep: hex(125, 140, 155),      // #7D8C9B, 3:1+ on ground and black
            alive: hex(22, 199, 119),           // #16C777, 153° (clear of amber, providers, and fault)
            aliveInk: hex(12, 107, 64),         // #0C6B40, 4.5:1+ on ground and well
            needsYouInk: hex(120, 75, 0),       // #784B00
            fault: hex(167, 25, 31),            // #A7191F, red
            band: ThemePack.night.palette
        )
SWIFT
)"
  color_scheme_line="colorScheme: .light,"
  corner_style=".round"
fi

pack_contents="$(cat <<SWIFT
import SwiftUI

extension ThemePack {
    /// ${display_name}: replace this sentence with a one-line description of the world.
    static let ${camel_name}: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
${palette_block}

        return ThemePack(
            id: "${id}",
            displayName: "${escaped_display_name}",
            accentLabel: String(localized: "${accent_label}"),
            momentsLabel: String(localized: "${escaped_moments_label}"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .dot,
            corners: ${corner_style},
            motion: .calm,
            glow: .soft,
            ${color_scheme_line}
            // twinId: "<opposite-lightness-pack-id>",
            moments: [.glowReveal]
            // Add a comma after moments above when uncommenting backdrop or creature:
            // backdrop: .${camel_name}Backdrop,
            // creature: .${camel_name}Mark
        )
    }()
}

// Optional ambient backdrop (draws below the band only; dropped under Increase Contrast).
// For animation, wrap in a TimelineView with \`paused: !ctx.animates\` at <= 12 fps.
//
// private extension ThemeEffect {
//     static let ${camel_name}Backdrop = ThemeEffect(id: "${id}-backdrop") { ctx in
//         let line = ctx.theme.palette.aliveFill.opacity(0.05)
//         Canvas { context, size in
//             for y in stride(from: 0, to: size.height, by: 16) {
//                 context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(line))
//             }
//         }
//     }
// }

// Optional custom creature (requires \`avatar: .dot\`; working, idle, and asleep must differ by shape).
// Wrap the label in String(localized: ...) and add its key to Localizable.xcstrings when enabling.
//
// private extension ThemeCreature {
//     static let ${camel_name}Mark = ThemeCreature(id: "${id}-mark", label: "Mark") { ctx in
//         Canvas { context, _ in
//             let rect = CGRect(origin: .zero, size: CGSize(width: ctx.size, height: ctx.size)).insetBy(dx: 2, dy: 2)
//             context.fill(Path(ellipseIn: rect), with: .color(ctx.color))
//         }
//         .frame(width: ctx.size, height: ctx.size)
//     }
// }
SWIFT
)"

if [[ "$dry_run" -eq 1 ]]; then
  echo "[dry-run] Would create: $rel_pack_file"
  echo "[dry-run] Would register in: $rel_registry_file"
  echo "[dry-run] Would insert line before '    ]' in ThemePack.allPacks:"
  echo "  $registry_line"
  echo "[dry-run] Would add to ThemeExtension.all in $rel_ext_file:"
  echo "  $ext_line"
  echo "[dry-run] Identifiers: static let $camel_name | id: \"$id\" | mode: $mode"
else
  printf '%s\n' "$pack_contents" > "$pack_file"

  python3 - "$registry_file" "$registry_line" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
line = sys.argv[2]
text = path.read_text(encoding="utf-8")

pattern = re.compile(r'(static let allPacks:\s*\[ThemePack\]\s*=\s*\[.*?\n)(    \])', re.S)
match = pattern.search(text)
if not match:
    print("error: could not locate insertion point in ThemePacks.swift", file=sys.stderr)
    sys.exit(1)

updated = text[:match.start(2)] + line + "\n" + text[match.start(2):]
path.write_text(updated, encoding="utf-8")
PY

  python3 - "$ext_file" "$ext_line" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
line = sys.argv[2]
text = path.read_text(encoding="utf-8")

pattern = re.compile(r'(static let all: \[ThemeExtension\] = \[\n.*?)(    \]\n)', re.S)
match = pattern.search(text)
if not match:
    print("error: could not locate ThemeExtension.all; add this line by hand:\n" + line, file=sys.stderr)
    sys.exit(1)

path.write_text(text[:match.start(2)] + line + "\n" + text[match.start(2):], encoding="utf-8")
PY

  echo "Created: $rel_pack_file"
  echo "Updated: $rel_registry_file (+$registry_line)"
  echo "Updated: $rel_ext_file (+$ext_line)"
fi

cat <<CHECKLIST

Remaining checklist:
  1. Add translations in lazynotch/lazynotch/Localizable.xcstrings (ja, zh-Hans, zh-Hant, ko, vi):
     - "${moments_label}"  (new momentsLabel key — required before ThemePackRegistryTests passes)
     - "${accent_label}"   (already in catalog; add the new key if you change accentLabel)
     - If you enable the creature stub, wrap its label in String(localized:) and translate that key too.
  2. Gallery: the pack shows only while its ThemeExtension is on. The script added the entry to ThemeExtension.all;
     to ship a dark/light pair as one switch, merge both ids into one entry's packIds.
  3. Replace placeholder palette hexes/comment and tune style, backdrop, creature, or twinId.
  4. Update DESIGN.md (pack subsection, Signature Moments line, Provider Hue Rule sentence) and PRODUCT.md (Theming pack list).
  5. Run tests:
     xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch \\
       -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test \\
       CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \\
       -only-testing:Tests/ThemePackRegistryTests -only-testing:Tests/ThemeContractTests -only-testing:Tests/LocalizationCoverageTests
  6. Render previews:
     scripts/theme-previews.sh ${id}-a /tmp/lazynotch-${id}-a
     scripts/theme-previews.sh ${id}-b /tmp/lazynotch-${id}-b
CHECKLIST
