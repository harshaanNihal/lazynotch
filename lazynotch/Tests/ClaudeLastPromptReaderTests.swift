import XCTest
@testable import lazynotch

final class ClaudeLastPromptReaderTests: XCTestCase {
    func testFindsLastTypedPromptSkippingToolResultsMetaAndCommands() {
        let tail = [
            #"{"type":"user","message":{"role":"user","content":"first ask"}}"#,
            #"{"type":"user","message":{"role":"user","content":[{"type":"text","text":"fix the ring"}]}}"#,
            #"{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"ok"}]}}"#,
            #"{"type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"done"}]}}"#,
            #"{"type":"user","isMeta":true,"message":{"role":"user","content":"meta"}}"#,
            #"{"type":"user","message":{"role":"user","content":"<command-name>/clear</command-name>"}}"#,
            #"{"type":"user","message":{"role":"user","content":"   "}}"#,
            "partial line {not json",
        ].joined(separator: "\n")
        XCTAssertEqual(ClaudeLastPromptReader.lastPrompt(inTranscriptTail: tail), "fix the ring")
    }

    func testNoPromptYieldsNil() {
        XCTAssertNil(ClaudeLastPromptReader.lastPrompt(inTranscriptTail: #"{"type":"assistant"}"#))
        XCTAssertNil(ClaudeLastPromptReader.lastPrompt(transcriptPath: "/nonexistent/transcript.jsonl"))
    }
}
