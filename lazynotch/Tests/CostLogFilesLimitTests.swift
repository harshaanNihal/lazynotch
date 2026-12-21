import os
import XCTest
@testable import lazynotch

private func usageTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("usage-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

final class CostLogFilesLimitTests: XCTestCase {
    // usage 10
    func testAnOverLongLineIsSkippedAndTheLinesAroundItStillCount() throws {
        let dir = try usageTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("a.jsonl")
        let huge = String(repeating: "x", count: CostLogFiles.readChunkSize * 3 + 5)
        let text = "before\n\(huge)\nafter\n"
        try Data(text.utf8).write(to: url)

        var lines: [String] = []
        let offset = CostLogFiles.forEachLine(in: url, from: 0, maxLineBytes: CostLogFiles.readChunkSize * 3 / 2) {
            lines.append(String(decoding: $0, as: UTF8.self))
        }
        XCTAssertEqual(lines, ["before", "after"])
        XCTAssertEqual(offset, Int64(text.utf8.count))
    }

    func testAnOverLongLineStillBeingWrittenIsNotConsumed() throws {
        let dir = try usageTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("a.jsonl")
        try Data(("before\n" + String(repeating: "x", count: CostLogFiles.readChunkSize * 3)).utf8).write(to: url)

        var lines: [String] = []
        let offset = CostLogFiles.forEachLine(in: url, from: 0, maxLineBytes: CostLogFiles.readChunkSize) {
            lines.append(String(decoding: $0, as: UTF8.self))
        }
        XCTAssertEqual(lines, ["before"])
        XCTAssertEqual(offset, 7, "an unterminated line is read again once it has a newline")
    }
}

