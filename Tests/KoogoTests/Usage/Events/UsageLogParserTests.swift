import Foundation
import Testing

@testable import Usage

struct UsageLogParserTests {
  @Test
  func `a line cut after its marker is malformed for every provider`() throws {
    let lines: [(any UsageLogParser, String)] = [
      (ClaudeUsageLogParser(), ClaudeLog.assistant(model: "claude-opus-5", usage: #""input_tokens":10,"output_tokens":5"#)),
      (CodexUsageLogParser(), CodexLog.tokenUsageRecord(CodexLog.usage(input: 10, output: 5))),
      (
        PiUsageLogParser(),
        PiLog.assistant(id: "reply", parentID: nil, model: "model-a", usage: PiLog.usage(input: 10, cost: "0.01")),
      ),
    ]
    for (parser, line) in lines {
      for length in 1..<line.count {
        var parser = parser
        let cut = String(line.prefix(length))
        if type(of: parser).markers.contains(where: { cut.contains("\($0)") }) {
          #expect(throws: MalformedUsageRecord.self, "\(cut)") { try parser.parse(cut) }
        } else {
          try #expect(parser.parse(cut) == nil, "\(cut)")
        }
      }
    }
  }

  @Test
  func `trailing data makes a record malformed`() throws {
    var parser = ClaudeUsageLogParser()
    let line = ClaudeLog.assistant(model: "claude-opus-5", usage: #""input_tokens":10,"output_tokens":5"#)

    #expect(throws: (any Error).self) { try parser.parse(line + " garbage") }
    try #expect(parser.parse(line + " \t") != nil)
  }
}
