import Foundation
import KoogoCore
import Testing

@testable import Usage

struct ClaudeUsageTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `claude parses cache durations speed geo and search`() throws {
    var parser = ClaudeUsageLogParser()
    let line = ClaudeLog.assistant(
      model: "claude-opus-5",
      usage: """
        "input_tokens":10,"cache_read_input_tokens":20,"cache_creation_input_tokens":70,"output_tokens":40,"cache_creation":{"ephemeral_5m_input_tokens":30,"ephemeral_1h_input_tokens":40},"speed":"fast","inference_geo":"us","server_tool_use":{"web_search_requests":2}
        """,
    )

    let event = try parser.parse(line)

    #expect(event?.processedTokens == 140)
    try #expect(event?.charge == .priced(usd: "0.0236245", model: "claude-opus-5"))
  }

  @Test
  func `claude preserves aggregate cache creation without inventing duration`() throws {
    var parser = ClaudeUsageLogParser()
    let line = ClaudeLog.assistant(
      model: "claude-opus-5",
      usage: #""input_tokens":10,"cache_creation_input_tokens":70,"output_tokens":40"#,
    )

    let event = try parser.parse(line)

    #expect(event?.processedTokens == 120)
    try #expect(event?.charge == .priced(usd: "0.0014875", model: "claude-opus-5"))
  }

  @Test
  func `claude rejects inconsistent cache split`() {
    var parser = ClaudeUsageLogParser()
    let line = ClaudeLog.assistant(
      model: "claude-opus-5",
      usage: """
        "input_tokens":10,"cache_creation_input_tokens":70,"output_tokens":40,"cache_creation":{"ephemeral_5m_input_tokens":20,"ephemeral_1h_input_tokens":40}
        """,
    )

    #expect(throws: (any Error).self) { try parser.parse(line) }
  }

  @Test
  func `claude rejects billed replies without a message id`() {
    var parser = ClaudeUsageLogParser()
    let line = """
      {"type":"assistant","timestamp":"2026-08-25T12:00:00.000Z","requestId":"request","message":{"model":"claude-opus-5","usage":{"input_tokens":10,"output_tokens":40}}}
      """

    #expect(throws: (any Error).self) { try parser.parse(line) }
  }

  @Test
  func `claude identity combines the message and request ids`() throws {
    var parser = ClaudeUsageLogParser()
    let line = ClaudeLog.assistant(model: "claude-opus-5", usage: #""input_tokens":10,"output_tokens":40"#)
    let lines = [
      line,
      line.replacing(#""requestId":"request""#, with: #""requestId":"other""#),
      line.replacing(#""id":"message""#, with: #""id":"other""#),
    ]

    let ids = try lines.compactMap { try parser.parse($0)?.id }

    #expect(Set(ids).count == lines.count)
    try #expect(parser.parse(line)?.id == ids[0])
  }

  @Test
  func `claude skips zero usage synthetic replies`() throws {
    var parser = ClaudeUsageLogParser()
    let reply = ClaudeLog.assistant(
      model: "<synthetic>",
      usage: #""input_tokens":0,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":0"#,
    )

    for line in [reply, reply.replacing(#""requestId":"request","#, with: "")] {
      try #expect(parser.parse(line) == nil, "\(line)")
    }
  }

  @Test
  func `claude skips other lines that carry a request id`() throws {
    var parser = ClaudeUsageLogParser()
    let line = #"{"type":"attachment","timestamp":"2026-08-25T12:00:00.000Z","attachment":{"requestId":"request"}}"#

    try #expect(parser.parse(line) == nil)
  }

  @Test
  func `claude rejects overflowing token fields`() {
    var parser = ClaudeUsageLogParser()
    let line = ClaudeLog.assistant(
      model: "claude-opus-5",
      usage: """
        "input_tokens":0,"cache_creation_input_tokens":18446744073709551615,"output_tokens":0,"cache_creation":{"ephemeral_5m_input_tokens":18446744073709551615,"ephemeral_1h_input_tokens":1}
        """,
    )

    #expect(throws: (any Error).self) { try parser.parse(line) }
  }

  @Test
  func `claude reports unpriced models and billed options`() throws {
    for (model, usage) in [
      ("unknown-model", #""input_tokens":10,"output_tokens":40"#),
      ("claude-sonnet-4-6", #""input_tokens":10,"output_tokens":40,"speed":"fast""#),
      ("claude-sonnet-4-5", #""input_tokens":10,"output_tokens":40,"inference_geo":"us""#),
      ("claude-opus-5", #""input_tokens":10,"output_tokens":40,"speed":"turbo""#),
    ] {
      var parser = ClaudeUsageLogParser()

      try #expect(parser.parse(ClaudeLog.assistant(model: model, usage: usage))?.charge == .unpriced(.named(model)))
    }
  }

  @Test
  func `cold scan deduplicates claude partials and copies`() async throws {
    try workspace.write(ClaudeLog.session(output: 2), to: workspace.claudeProjects.appending(path: "project/main.jsonl"))
    try workspace.write(
      ClaudeLog.session(output: 40),
      to: workspace.claudeProjects.appending(path: "project/agent/copy.jsonl"),
    )

    let snapshot = await workspace.makePipeline().report().snapshot

    #expect(snapshot.todayTokens(.claude) == 50)
  }

  @Test
  func `claude charges match published rates`() throws {
    func usage(_ options: ClaudeBillableUsage.Options) -> ClaudeBillableUsage {
      ClaudeBillableUsage.stub(
        uncachedInput: 100_000,
        cachedInput: 100_000,
        cacheWrite5MinuteInput: 100_000,
        cacheWrite1HourInput: 100_000,
        output: 10_000,
        options: options,
      )
    }
    let standard = usage([])
    let fast = usage([.fastMode])
    let usInference = usage([.usInference])
    let shortPrompt = ClaudeBillableUsage.stub(uncachedInput: 50_000, cachedInput: 50_000, output: 10_000)

    for (model, usage, expectedUSD) in [
      ("claude-opus-5", standard, "2.425"),
      ("claude-opus-5", fast, "4.85"),
      ("claude-haiku-5-5", shortPrompt, "0.0105"),
      ("claude-haiku-5-5", standard, "0.2425"),
      ("claude-haiku-5-5", usInference, "0.26675"),
    ] {
      let expected = try UsageCharge.priced(usd: expectedUSD, model: .named(model))
      #expect(ClaudeUsagePricing.charge(model: .named(model), usage: usage) == expected)
    }
  }

  @Test
  func `absurd token counts saturate the cost instead of trapping`() {
    let usage = ClaudeBillableUsage.stub(uncachedInput: .max / 2, output: 1, options: [.fastMode, .usInference])

    #expect(
      ClaudeUsagePricing.charge(model: "claude-opus-5", usage: usage)
        == .priced(Picodollars(.max), model: "claude-opus-5")
    )
  }

  @Test
  func `claude alias resolves to canonical model`() {
    let usage = ClaudeBillableUsage.stub(uncachedInput: 1)

    #expect(
      ClaudeUsagePricing.charge(model: "claude-sonnet-4-5", usage: usage)
        == ClaudeUsagePricing.charge(model: "claude-sonnet-4-5-20250929", usage: usage)
    )
  }

  private let workspace: UsageTestWorkspace
}

extension ClaudeBillableUsage {
  fileprivate static func stub(
    uncachedInput: UInt64 = 0,
    cachedInput: UInt64 = 0,
    cacheWrite5MinuteInput: UInt64 = 0,
    cacheWrite1HourInput: UInt64 = 0,
    output: UInt64 = 0,
    options: ClaudeBillableUsage.Options = [],
  ) -> Self {
    guard
      let tokens = ClaudeTokenUsage(
        input: uncachedInput,
        cacheRead: cachedInput,
        cacheWriteFiveMinute: cacheWrite5MinuteInput,
        cacheWriteOneHour: cacheWrite1HourInput,
        output: output,
      )
    else {
      preconditionFailure("invalid claude usage fixture")
    }
    return ClaudeBillableUsage(tokens: tokens, options: options, webSearchRequests: 0)
  }
}
