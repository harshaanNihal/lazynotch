import Foundation
import XCTest
@testable import lazynotch

final class LegacyCleanupTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "LegacyCleanupTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testRunDeletesLegacyKeychainItemsAndUserDefaultsKeysOnce() {
        for key in LegacyCleanup.legacyUserDefaultsKeys {
            defaults.set("stale-value", forKey: key)
        }
        defaults.set("keep-me", forKey: "unrelatedKey")

        var deletedItems: [(service: String, account: String)] = []
        LegacyCleanup.run(defaults: defaults) { service, account in
            deletedItems.append((service, account))
            return true
        }

        XCTAssertTrue(defaults.bool(forKey: LegacyCleanup.completedKey))
        XCTAssertEqual(deletedItems.map(\.service), ["com.lazynotch.app", "com.lazynotch.app"])
        XCTAssertEqual(deletedItems.map(\.account), LegacyCleanup.legacyKeychainAccounts)
        for key in LegacyCleanup.legacyUserDefaultsKeys {
            XCTAssertNil(defaults.object(forKey: key))
        }
        XCTAssertEqual(defaults.string(forKey: "unrelatedKey"), "keep-me")

        // Second run is a no-op because the completed flag is set.
        defaults.set("readded", forKey: LegacyCleanup.legacyUserDefaultsKeys[0])
        deletedItems.removeAll()

        LegacyCleanup.run(defaults: defaults) { service, account in
            deletedItems.append((service, account))
            return true
        }

        XCTAssertTrue(deletedItems.isEmpty)
        XCTAssertEqual(defaults.string(forKey: LegacyCleanup.legacyUserDefaultsKeys[0]), "readded")
    }
}
