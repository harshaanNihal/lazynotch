import XCTest
@testable import lazynotch

final class PermissionRuleDangerTests: XCTestCase {
    func testDangerousRules() {
        let rules = [
            "Bash(rtk git *)", "Bash(git *)", "Bash(git push:*)", "Bash(FOO=1 git push:*)",
            "Bash(cd x && npm test)", "Bash(/bin/rm:*)", "Bash(git * main)", "Bash(*)", "Bash",
            "Bash(zsh -lic 'x')", "Bash(node -e \"x\")", "Bash(xargs -0 npx prettier --write)",
            "Read", "Edit(src/**)", "mcp__db__exec", "Read, Bash(git push:*)",
            "Bash(npm test:*), Bash(git push:*)", "Bash(rm -rf node_modules)",
        ]
        for rule in rules {
            XCTAssertTrue(PermissionRisk.isDangerousRule(rule), rule)
        }
    }

    func testSafeRules() {
        let rules = [
            "Bash(npm test:*)", "Bash(npm test *)", "Bash(swift build:*)",
            "Bash(NODE_OPTIONS=--max-old-space-size=4096 npx tsc --noEmit)",
            "Bash(npm test:*), Bash(npm run lint:*)", "WebFetch(domain:example.com)",
        ]
        for rule in rules {
            XCTAssertFalse(PermissionRisk.isDangerousRule(rule), rule)
        }
    }
}
