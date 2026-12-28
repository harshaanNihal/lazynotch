#!/usr/bin/env bash
# Scaffolds a feature extension without a tab: store, settings view and test, plus the ExtensionID case,
# the catalog entry and the settings switch case. Everything is checked before anything is written.
# Usage: scripts/new-extension.sh [--dry-run] <id> "<Name>" "<One-line summary>" <sf-symbol>
set -euo pipefail

dry_run=0
if [[ "${1:-}" == "--dry-run" ]]; then
  dry_run=1
  shift
fi

if [[ $# -ne 4 ]]; then
  echo "Usage: scripts/new-extension.sh [--dry-run] <id> \"<Name>\" \"<One-line summary>\" <sf-symbol>" >&2
  exit 2
fi

repo_root="$(cd "$(dirname "$0")/.." && pwd)"

python3 -I - "$repo_root/lazynotch" "$dry_run" "$@" <<'PY'
import pathlib, re, sys

root = pathlib.Path(sys.argv[1])
dry_run = sys.argv[2] == "1"
ident, name, summary, symbol = sys.argv[3:]

def fail(message):
    sys.exit("error: " + message)

if not re.fullmatch(r"[a-z][A-Za-z0-9]*", ident):
    fail(f"id '{ident}' must be lowerCamelCase letters and digits (e.g. 'weather' or 'buildStatus').")
# Swift keywords, ExtensionID's own members, and the words NOTCHDECK_EXTENSIONS treats specially.
reserved = """as break case catch class continue default defer deinit do else enum extension fallthrough false
    fileprivate for func guard if import in init inout internal is let nil operator private protocol public
    repeat rethrows return self static struct subscript super switch throw throws true try typealias var where
    while key rawValue allCases isOn hashValue none themes""".split()
if ident.lower() in (word.lower() for word in reserved):
    fail(f"id '{ident}' is reserved.")
for label, value in (("name", name), ("summary", summary)):
    # These would break, or change the catalog key of, a String(localized:) literal.
    if not value.strip() or not value.isprintable() or any(c in value for c in '"\\%'):
        fail(f'{label} must be one non-empty line without " \\ or %.')
if not re.fullmatch(r"[a-z0-9]+(\.[a-z0-9]+)*", symbol):
    fail(f"'{symbol}' is not an SF Symbol name (e.g. 'cloud.sun').")

pascal = ident[0].upper() + ident[1:]
app = root / "lazynotch"
host = app / "Extensions/Host"
id_file, catalog_file, view_file = (host / f for f in ("ExtensionID.swift", "Extensions.swift", "ExtensionSettingsView.swift"))
texts = {f: f.read_text(encoding="utf-8") for f in (id_file, catalog_file, view_file)}

if ident.lower() in (i.lower() for i in re.findall(r'case \.(\w+): "', texts[id_file])):
    fail(f"extension id '{ident}' already exists.")
if name.casefold() in (n.casefold() for n in re.findall(r'name: String\(localized: "([^"]*)"\)', texts[catalog_file])):
    fail(f"an extension named '{name}' already exists.")
folder = app / "Extensions" / pascal
if pascal.lower() in (p.name.lower() for p in folder.parent.iterdir()):
    fail(f"folder Extensions/{pascal} already exists (ignoring case).")
new_types = {f"{pascal}{suffix}".lower() for suffix in ("Store", "SettingsView", "ExtensionTests")}
for source in [*app.rglob("*.swift"), *(root / "Tests").rglob("*.swift")]:
    declared = re.findall(r"\b(?:struct|class|enum|actor|protocol|typealias)\s+(\w+)", source.read_text(encoding="utf-8"))
    if new_types & {t.lower() for t in [source.stem, *declared]}:
        fail(f"'{pascal}' collides with a type or file in {source.relative_to(root.parent)}; choose another id.")

def insert(file, pattern, addition):
    """Puts `addition` right after the pattern's first group."""
    match = re.search(pattern, texts[file], re.S)
    if not match:
        fail(f"no insertion point in {file.relative_to(root.parent)}; follow docs-site/src/content/docs/develop/extension.md by hand.")
    texts[file] = texts[file][:match.end(1)] + addition + texts[file][match.end(1):]

insert(id_file, r"(\n    case day,.*?)\n\n    var key", f"\n    case {ident}")
insert(id_file, r'(switch self \{.*?)\n        \}\n    \}', f'\n        case .{ident}: "extension.{ident}"')
insert(catalog_file, r"(static let all: \[FeatureExtension\] = \[\n.*?\n)    \]\n", f"""        FeatureExtension(
            id: .{ident}, name: String(localized: "{name}"),
            summary: String(localized: "{summary}"),
            symbol: "{symbol}", settings: .extension(.{ident}),
            activate: {{ {pascal}Store.resumeIfCreated() }},
            deactivate: {{ {pascal}Store.stopIfCreated() }}
        ),
""")
insert(view_file, r"(switch id \{.*?)\n        \}\n    \}", f"\n        case .{ident}: {pascal}SettingsView()")

new_files = {
    folder / f"{pascal}Store.swift": f"""import Foundation

/// The {pascal} extension's background work. Built on first use, so an off extension costs nothing.
@MainActor
final class {pascal}Store {{
    static let shared: {pascal}Store = {{
        isCreated = true
        return {pascal}Store()
    }}()
    private(set) static var isCreated = false

    /// Off: stop the work. Never builds the store to do it.
    static func stopIfCreated() {{
        guard isCreated else {{ return }}
        shared.stop()
    }}

    /// On again: restart, if the store was ever built.
    static func resumeIfCreated() {{
        guard isCreated else {{ return }}
        shared.start()
    }}

    private init() {{ start() }}

    /// Start timers and observers here. Must be safe to call twice.
    private func start() {{}}

    private func stop() {{}}
}}
""",
    folder / f"{pascal}SettingsView.swift": f"""import SwiftUI

/// The {pascal} extension's settings.
struct {pascal}SettingsView: View {{
    var body: some View {{
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {{
            // Replace with SettingsToggleRow and friends (Views/SettingsRowViews.swift).
            SettingsHint("{summary}")
        }}
    }}
}}
""",
    root / f"Tests/{pascal}ExtensionTests.swift": f"""import XCTest
@testable import lazynotch

@MainActor
final class {pascal}ExtensionTests: XCTestCase {{
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {{
        super.setUp()
        suiteName = "com.lazynotch.app.tests.{re.sub("[^a-z]", "", ident.lower())}.\\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }}

    override func tearDown() {{
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }}

    func testActivatesOnceAndDeactivatesOnce() {{
        var activations = 0
        var deactivations = 0
        let catalog = [FeatureExtension(
            id: .{ident}, name: "", summary: "", symbol: "",
            activate: {{ activations += 1 }}, deactivate: {{ deactivations += 1 }}
        )]

        Extensions.set(.{ident}, on: true, in: defaults, catalog: catalog)
        Extensions.set(.{ident}, on: true, in: defaults, catalog: catalog)
        XCTAssertEqual(activations, 1)

        Extensions.set(.{ident}, on: false, in: defaults, catalog: catalog)
        Extensions.set(.{ident}, on: false, in: defaults, catalog: catalog)
        XCTAssertEqual(deactivations, 1)
    }}

    func testDeactivatingWithoutActivatingBuildsNothing() {{
        let before = {pascal}Store.isCreated
        Extensions.feature(.{ident})?.deactivate()
        XCTAssertEqual({pascal}Store.isCreated, before)
    }}
}}
""",
}

if not dry_run:
    folder.mkdir()
    for file, text in new_files.items():
        file.write_text(text, encoding="utf-8")
    for file, text in texts.items():
        file.write_text(text, encoding="utf-8")

for verb, files in (("create", new_files), ("update", texts)):
    for file in files:
        print(f"{'[dry-run] would ' + verb if dry_run else verb + 'd'}: {file.relative_to(root.parent)}")

print(f"""
Still to do by hand:
  1. Translations (required: LocalizationCoverageTests fails without them). In lazynotch/lazynotch/Localizable.xcstrings
     add these keys, each in ja, ko, vi, zh-Hans and zh-Hant with state "translated":
       - "{name}"
       - "{summary}"
     Add any other string you put in a view too; no test notices one that is missing from the catalog.
  2. Tab (optional): see "Add a tab" in docs-site/src/content/docs/develop/extension.md.
  3. Privacy: if it reads or sends anything, update docs-site/src/content/docs/privacy.md and lazynotch/lazynotch/Views/PrivacySettingsView.swift.
  4. Docs: add docs-site/src/content/docs/extensions/<page>.md (and its sidebar line in docs-site/astro.config.mjs), and README.md if users will see the change.
  5. Tests: scripts/test.sh all""")
PY
