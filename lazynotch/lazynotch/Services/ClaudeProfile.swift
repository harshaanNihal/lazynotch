import Foundation

/// The Claude account behind a usage login, from `/api/oauth/profile`. Every field is optional because the shape isn't documented.
struct ClaudeProfile: Decodable, Equatable {
    struct Account: Decodable, Equatable {
        var email: String?
        var displayName: String?
        var fullName: String?

        enum CodingKeys: String, CodingKey {
            case email
            case displayName = "display_name"
            case fullName = "full_name"
        }
    }

    struct Organization: Decodable, Equatable {
        var name: String?
        var organizationType: String?

        enum CodingKeys: String, CodingKey {
            case name
            case organizationType = "organization_type"
        }
    }

    var account: Account?
    var organization: Organization?

    /// Email (or name), plus the organization when it isn't the personal default. Nil when there's nothing to show.
    var summary: String? {
        let who = [account?.email, account?.displayName, account?.fullName].compactMap(Self.trimmed).first
        guard let who else { return nil }
        guard let org = Self.trimmed(organization?.name),
              !["personal", "individual"].contains(organization?.organizationType?.lowercased() ?? ""),
              !who.localizedCaseInsensitiveContains(org),
              !org.localizedCaseInsensitiveContains(who),
              !org.localizedCaseInsensitiveContains("'s organization")
        else { return who }
        return "\(who) · \(org)"
    }

    private static func trimmed(_ value: String?) -> String? {
        let text = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return text?.isEmpty == false ? text : nil
    }
}

extension ClaudeUsageService {
    private static let profileURL = URL(string: "https://api.anthropic.com/api/oauth/profile")!

    /// Fetches once per token; any failure leaves the line hidden.
    func fetchProfileIfNeeded(with accessToken: String, userAgent: String) async {
        guard AppSettings.showsClaudeAccount, profileToken != accessToken else { return }
        profileToken = accessToken
        let request = Self.oauthRequest(url: Self.profileURL, accessToken: accessToken, userAgent: userAgent)
        guard let (data, response) = try? await dependencies.fetchUsage(request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let profile = try? JSONDecoder().decode(ClaudeProfile.self, from: data),
              AppSettings.showsClaudeAccount, profileToken == accessToken
        else {
            if profileToken == accessToken { profileToken = nil }
            return
        }
        claudeProfile = profile
    }

    /// For when the setting turns on between polls.
    func refreshProfile() async {
        guard let token = cachedToken, let userAgent = await resolveUserAgent() else { return }
        await fetchProfileIfNeeded(with: token, userAgent: userAgent)
    }

    func clearProfile() {
        claudeProfile = nil
        profileToken = nil
    }
}

extension ClaudeUsageServices {
    func setProfileShown(_ on: Bool) {
        let all = [defaultService] + Array(services.values)
        if on {
            Task { for service in all { await service.refreshProfile() } }
        } else {
            all.forEach { $0.clearProfile() }
        }
    }
}
