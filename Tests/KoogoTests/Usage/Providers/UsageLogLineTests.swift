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
  func `logged dollars round half up to whole picodollars`() throws {
    var parser = PiUsageLogParser()
    for (cost, picodollars) in [
      ("0.125", UInt64(125_000_000_000)),
      ("1.2e-5", 12_000_000),
      ("12E+1", 120_000_000_000_000),
      ("0.0000000000015", 2),
      ("0.0000000000014999", 1),
      ("0.12345678901234567", 123_456_789_012),
      ("0.12345678901234567890123", 123_456_789_012),
      ("1e-40", 0),
    ] {
      let line = PiLog.assistant(id: "reply", parentID: nil, model: "model-a", usage: PiLog.usage(input: 1, cost: cost))
      let event = try #require(parser.parse(line)?.event, "\(cost)")
      #expect(event.record.cost == Picodollars(picodollars), "\(cost)")
    }
    for cost in ["-0.01", "1e30"] {
      let line = PiLog.assistant(id: "reply", parentID: nil, model: "model-a", usage: PiLog.usage(input: 1, cost: cost))
      #expect(throws: (any Error).self, "\(cost)") { try parser.parse(line) }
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
