import Foundation
import Testing
@testable import lazynotch

struct ClaudeProfileTests {
    private func decode(_ json: String) throws -> ClaudeProfile {
        try JSONDecoder().decode(ClaudeProfile.self, from: Data(json.utf8))
    }

    @Test func decodesFullProfile() throws {
        let profile = try decode(#"{"account":{"email":"a@b.co","display_name":"A","full_name":"Ann B"},"organization":{"name":"Acme","organization_type":"claude_team"}}"#)
        #expect(profile.account?.email == "a@b.co")
        #expect(profile.organization?.name == "Acme")
        #expect(profile.summary == "a@b.co · Acme")
    }

    @Test func toleratesMissingFields() throws {
        #expect(try decode("{}").summary == nil)
        #expect(try decode(#"{"account":{"display_name":"Ann"}}"#).summary == "Ann")
        #expect(try decode(#"{"account":{"email":"a@b.co"}}"#).summary == "a@b.co")
    }

    @Test func hidesPersonalOrganization() throws {
        #expect(try decode(#"{"account":{"email":"a@b.co"},"organization":{"name":"Ann","organization_type":"personal"}}"#).summary == "a@b.co")
        #expect(try decode(#"{"account":{"email":"a@b.co"},"organization":{"name":"a@b.co's Organization"}}"#).summary == "a@b.co")
    }
}
