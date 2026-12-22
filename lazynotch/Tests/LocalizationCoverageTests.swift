import XCTest
@testable import lazynotch

final class LocalizationCoverageTests: XCTestCase {
    // Keys copied verbatim from Localizable.xcstrings — note the ASCII "..." in "Downloading...".
    private let sampleKeys = [
        "Launch at Login", "Downloading...", "Check for Updates", "Sessions", "Plan Mode",
        // Clusters found during render-check that auto-extraction missed (empty-state, cost, services):
        "Waiting for activity", "Today", "Top model", "Stale data", "Network error, retrying in %llds",
        "Expand on hover",
        // Hand-edited into the catalog outside Xcode, so verify they survive the .lproj round-trip:
        "Report an Issue", "Sponsor", "Auto", "Latest agent", "Daily",
        "Start Claude Code, Codex or Devin to begin tracking",
        "%@ plan", "No daily or weekly quota",
        // Shown in code paths that used to bypass the catalog:
        "Permission Request", "Yes", "Yes, and don't ask again", "No", "%@ wants to proceed", "Tool",
        "Reading %@", "Writing %@", "Editing %@", "Searching: %@", "Finding: %@",
        "Type a custom answer", "Try again", "Custom Sound", "Claude Usage", "Space", "Key %lld",
        "%@ API returned HTTP %lld: %@", "Token expired.",
        // VoiceOver labels and tooltips for icon-only buttons and color swatches:
        "Orange", "Blue", "Green", "Purple", "Pink", "Teal",
        "Pin panel", "Unpin panel", "Mute", "Unmute", "Settings", "Close",
        "Remove session", "Rename", "Delete", "Save API key", "Use custom model",
        "Previous question", "Next question", "Submit answer",
        // Settings › Appearance › Usage ring:
        "Show", "The fullest limit of every provider", "The ring is off. Turn it on with Notch left or Notch right.",
        "%@ extra usage, %lld%%", "%@ has no limit", "Nothing to show right now, so the ring is hidden.",
        "Nothing to show for %@ right now, so the ring is hidden.",
    ]
    private let targetLocales = ["ja", "zh-Hans", "zh-Hant", "ko", "vi"]

    func testSampledKeysAreTranslatedInEachLocale() throws {
        for locale in targetLocales {
            let path = try XCTUnwrap(
                Bundle.main.path(forResource: locale, ofType: "lproj"),
                "Missing \(locale).lproj in app bundle"
            )
            let bundle = try XCTUnwrap(Bundle(path: path))
            for key in sampleKeys {
                let value = bundle.localizedString(forKey: key, value: key, table: nil)
                XCTAssertNotEqual(value, key, "\(locale) is missing a translation for \"\(key)\"")
            }
        }
    }

    // The day title drops its date in translations on purpose; see its catalog comment.
    private static let keysAllowedToDropPlaceholders: Set<String> = ["cost.dayTokensTitle"]

    func testEveryCatalogKeyIsTranslatedInEachLocaleWithTheSamePlaceholders() throws {
        let catalogURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("lazynotch/Localizable.xcstrings")
        let catalog = try JSONDecoder().decode(StringCatalog.self, from: Data(contentsOf: catalogURL))
        var problems: [String] = []

        for (key, entry) in catalog.strings where entry.shouldTranslate != false {
            let sourceValue = entry.localizations?["en"]?.stringUnit?.value ?? key
            for locale in targetLocales {
                let units = entry.localizations?[locale]?.allStringUnits ?? []
                guard !units.isEmpty, units.allSatisfy({ $0.state == "translated" }) else {
                    problems.append("\(locale) has no translation for \"\(key)\"")
                    continue
                }
                for unit in units where !Self.keysAllowedToDropPlaceholders.contains(key)
                    && Self.placeholders(in: unit.value) != Self.placeholders(in: sourceValue) {
                    problems.append("\(locale) changes the placeholders of \"\(key)\": \"\(unit.value)\"")
                }
            }
        }

        XCTAssertEqual(problems.sorted(), [])
    }

    /// The UI falls back to English silently, so a feature extension's name, summary or requirement missing from the catalog fails here.
    /// Theme extensions have no text of their own: their row shows the pack names, which are proper nouns.
    @MainActor
    func testEveryFeatureExtensionTextIsInTheCatalogInAllLanguages() throws {
        let catalogURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("lazynotch/Localizable.xcstrings")
        let catalog = try JSONDecoder().decode(StringCatalog.self, from: Data(contentsOf: catalogURL))
        var problems: [String] = []

        for feature in Extensions.all {
            for text in [feature.name, feature.summary, feature.requirement].compactMap({ $0 }) {
                guard let entry = catalog.strings[text] else {
                    problems.append("\(feature.id) text \"\(text)\" is not in the catalog")
                    continue
                }
                for locale in targetLocales {
                    let units = entry.localizations?[locale]?.allStringUnits ?? []
                    if units.isEmpty || !units.allSatisfy({ $0.state == "translated" }) {
                        problems.append("\(locale) has no translation for \"\(text)\" (\(feature.id))")
                    }
                }
            }
        }

        XCTAssertEqual(problems.sorted(), [])
    }

    func testEnglishModelCountUsesTheSingularForOneModel() throws {
        let english = try localeBundle("en")

        XCTAssertEqual(String(localized: "Found \(1) models at this endpoint.", bundle: english), "Found 1 model at this endpoint.")
    }

    func testPlaceholderCheckAcceptsATranslationThatReordersNumberedArguments() {
        XCTAssertEqual(Self.placeholders(in: "%2$lld 件 %1$@"), Self.placeholders(in: "%@ has %lld"))
    }

    func testPlaceholderCheckRejectsATranslationThatRepeatsAnArgument() {
        XCTAssertNotEqual(Self.placeholders(in: "%1$@ / %1$@"), Self.placeholders(in: "%@ / %@"))
    }

    func testPlaceholderCheckRejectsATranslationThatSkipsToAnOutOfRangeArgument() {
        XCTAssertNotEqual(Self.placeholders(in: "%1$@ / %3$@"), Self.placeholders(in: "%@ / %@"))
    }

    /// Each argument's number and kind, in argument order. Unnumbered placeholders count 1, 2, 3…, so a
    /// translation may reorder arguments with `%2$@` but can't repeat, skip or invent one.
    private static func placeholders(in value: String) -> [String] {
        let matches = value.matches(of: /%(?:(\d+)\$)?(lld|llu|ld|lu|lf|d|u|@|\.\d+f|f)/)
        let arguments = matches.enumerated().map { position, match in
            (number: match.output.1.flatMap { Int($0) } ?? position + 1, kind: String(match.output.2))
        }
        return arguments.sorted { $0.number < $1.number }.map { "\($0.number):\($0.kind)" }
    }

    private struct StringCatalog: Decodable {
        let strings: [String: Entry]

        struct Entry: Decodable {
            let shouldTranslate: Bool?
            let localizations: [String: Localization]?
        }

        struct Localization: Decodable {
            let stringUnit: StringUnit?
            /// Plural and device variations, e.g. `["plural": ["one": …, "other": …]]`.
            let variations: [String: [String: Localization]]?

            var allStringUnits: [StringUnit] {
                (stringUnit.map { [$0] } ?? [])
                    + (variations ?? [:]).values.flatMap { $0.values.flatMap(\.allStringUnits) }
            }
        }

        struct StringUnit: Decodable {
            let state: String
            let value: String
        }
    }

    func testTokenCountKeepsItsPlaceholderInEveryLanguage() throws {
        for locale in targetLocales {
            let tokenCount = try localeBundle(locale).localizedString(forKey: "%@ toks", value: nil, table: nil)

            XCTAssertTrue(tokenCount.contains("%@"), "\(locale) dropped the token count from \"%@ toks\"")
        }
    }

    func testHoveredDayTokenTitleShowsTheDateInEnglishAndOmitsItInTranslations() throws {
        let dayLabel = "Dec 28"
        let expectedTitles = [
            "en": "Dec 28 tokens",
            "ja": "トークン",
            "ko": "토큰",
            "vi": "Token",
            "zh-Hans": "词元",
            "zh-Hant": "Token",
        ]

        for (locale, expectedTitle) in expectedTitles {
            let title = CostDashboardView.dayTokensTitle(dayLabel: dayLabel, bundle: try localeBundle(locale))

            XCTAssertEqual(title, expectedTitle, locale)
        }
    }

    private func localeBundle(_ locale: String) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: locale, ofType: "lproj"), "Missing \(locale).lproj")
        return try XCTUnwrap(Bundle(path: path))
    }

    func testIntInterpolationResolvesThroughStringLocalized() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "ja", ofType: "lproj"))
        let ja = try XCTUnwrap(Bundle(path: path))
        let resolved = String(localized: "Network error, retrying in \(60)s", bundle: ja)
        XCTAssertEqual(resolved, "ネットワークエラー。60秒後に再試行します")
    }
}
