import Foundation

enum CostStatFormatter {
    private static let usdFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale(identifier: "en_US")
        f.currencyCode = "USD"
        f.currencySymbol = "$"
        f.usesGroupingSeparator = true
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    static func tokens(_ n: Int) -> String {
        // Token counts read as K/M/B everywhere; en_IN would otherwise give "430Cr".
        n.formatted(.number.notation(.compactName).locale(Locale(identifier: "en_US")))
    }

    static func usd(_ amount: Double) -> String {
        usdFormatter.string(from: NSNumber(value: amount)) ?? String(format: "$%.2f", amount)
    }

    /// Stat totals: whole dollars from $1,000 up, cents below.
    static func usdStat(_ amount: Double) -> String {
        abs(amount) >= 1000
            ? amount.formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")).precision(.fractionLength(0)))
            : usd(amount)
    }

    /// Whole dollars drop the cents ("$20"); anything else shows two decimals.
    static func usdTrimmed(_ value: Double) -> String {
        let fractionDigits = value == value.rounded() ? 0 : 2
        return value.formatted(
            .currency(code: "USD")
                .locale(Locale(identifier: "en_US"))
                .precision(.fractionLength(fractionDigits))
        )
    }

    private static let gptPrefix = "GPT-"
    private static let longestPrefixedGptName = "GPT-5.5"

    /// `compact`: drop "GPT-" from long GPT names so they fit a stat column; rows with room pass false.
    /// Devin cloud spend is keyed by agent mode, not model; these are the modes the generic rules below misname.
    private static let devinModeNames: [String: String] = [
        DevinCloudSpendLedger.unknownMode: String(localized: "Preview", comment: "Devin's research-preview agent mode, in the cost chart."),
        "normal": "Agent",
        "fast-ultra": "Fast Ultra",
    ]

    static func modelName(_ raw: String, compact: Bool = true) -> String {
        if let devinModeName = devinModeNames[raw] { return devinModeName }
        var s = raw
        if let slash = s.lastIndex(of: "/") { s = String(s[s.index(after: slash)...]) }
        // Antigravity names carry the effort level ("Gemini 4 Hydrogen (High)"); the stat needs only the model.
        if s.hasSuffix(")"), let open = s.lastIndex(of: "("), open > s.startIndex {
            s = String(s[..<open]).trimmingCharacters(in: .whitespaces)
        }
        if s.lowercased().hasPrefix("gpt") {
            let named = "GPT" + s.dropFirst(3)
            guard compact, named.count > longestPrefixedGptName.count, named.hasPrefix(gptPrefix) else {
                return named
            }
            return String(named.dropFirst(gptPrefix.count))
        }
        if s.hasPrefix("claude-") { s.removeFirst("claude-".count) }
        if s.lowercased().hasPrefix("swe-") {
            return sweModelName(s.split(separator: "-").dropFirst().map(String.init))
        }
        let parts = s.split(separator: "-").map(String.init)
        guard let family = parts.first, !family.isEmpty else { return raw }
        let name = family.prefix(1).uppercased() + family.dropFirst()
        let version = parts.dropFirst().joined(separator: ".")
        return version.isEmpty ? name : "\(name) \(version)"
    }

    private static func sweModelName(_ parts: [String]) -> String {
        let version = parts.prefix { Int($0) != nil }
        guard !version.isEmpty else {
            return (["SWE"] + parts.map { $0.prefix(1).uppercased() + $0.dropFirst() }).joined(separator: " ")
        }
        return "SWE-" + version.joined(separator: ".")
    }
}
