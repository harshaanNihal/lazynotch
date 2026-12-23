import SQLite3
import XCTest
@testable import lazynotch

final class ReadOnlySQLiteTests: XCTestCase {
    private var folder: URL!
    private var database: String { folder.appendingPathComponent("it's 100% #1.sqlite").path }

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try sqlite("PRAGMA journal_mode=WAL; CREATE TABLE t(x); INSERT INTO t VALUES(7); PRAGMA wal_checkpoint(TRUNCATE);")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    func testReadsAWALDatabaseWhoseAppClosedCleanly() throws {
        // macOS's sqlite3 keeps these two on close; the SQLite inside other apps removes them.
        for suffix in ["-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: database + suffix)
        }

        XCTAssertEqual(CodexFileSystem.runSQLite(query: "SELECT x FROM t;", databasePath: database), "7")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 1, "Reading left files behind")
    }

    func testReadsRowsStillInTheWAL() throws {
        try sqlite("INSERT INTO t VALUES(8);")
        XCTAssertEqual(CodexFileSystem.runSQLite(query: "SELECT max(x) FROM t;", databasePath: database), "8")
    }

    func testNeverWrites() throws {
        _ = CodexFileSystem.runSQLite(query: "DELETE FROM t;", databasePath: database)
        XCTAssertEqual(CodexFileSystem.runSQLite(query: "SELECT count(*) FROM t;", databasePath: database), "1")
    }

    func testRespectsTheLockOfADatabaseWithoutWAL() throws {
        try sqlite("PRAGMA journal_mode=DELETE;")
        XCTAssertEqual(CodexFileSystem.runSQLite(query: "SELECT x FROM t;", databasePath: database), "7")

        var writer: OpaquePointer?
        XCTAssertEqual(sqlite3_open(database, &writer), SQLITE_OK)
        defer { sqlite3_close(writer) }
        XCTAssertEqual(sqlite3_exec(writer, "BEGIN EXCLUSIVE;", nil, nil, nil), SQLITE_OK)
        XCTAssertNil(CodexFileSystem.runSQLite(query: "SELECT x FROM t;", databasePath: database), "Read past the writer's lock")
    }

    private func sqlite(_ sql: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [database, sql]
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }
}
