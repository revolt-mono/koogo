import Foundation
import Testing

@testable import Usage

struct UsageLogLineTests {
  @Test
  func `similar and non string record kinds are skipped`() throws {
    let line = ClaudeLog.assistant(model: "claude-opus-5", usage: #""input_tokens":10,"output_tokens":5"#)
    for kind in [#""assistant-extra""#, #""assistanx""#, #""assistant\t""#, "null", "1", #"["assistant"]"#] {
      var parser = ClaudeUsageLogParser()
      let changed = line.replacing(#""type":"assistant""#, with: "\"type\":\(kind)")
      try #expect(parser.parse(changed) == nil, "\(kind)")
    }
  }

  @Test
  func `a line cut anywhere is malformed for every provider`() throws {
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
        #expect(throws: MalformedUsageRecord.self, "\(line.prefix(length))") {
          try parser.parse(String(line.prefix(length)))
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
