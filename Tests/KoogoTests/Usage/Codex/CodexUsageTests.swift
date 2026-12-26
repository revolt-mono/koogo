import Foundation
import KoogoCore
import Testing

@testable import Usage

struct CodexUsageTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `codex records that name a model ignore the turn context`() throws {
    let usage = CodexLog.usage(input: 100, output: 20)
    let named = CodexLog.tokenUsageRecord(usage, model: "gpt-6-luna")
    var parser = CodexUsageLogParser()

    try #expect(parser.parse(named)?.record?.model == "gpt-6-luna")
    try #expect(parser.parse(CodexLog.turn(model: "gpt-6-sol")) == nil)
    try #expect(parser.parse(named)?.record?.model == "gpt-6-luna")
    try #expect(parser.parse(CodexLog.tokenUsageRecord(usage))?.record?.model == "gpt-6-sol")
  }

  @Test
  func `codex records without a model are skipped before the first turn context`() throws {
    var parser = CodexUsageLogParser()
    let request = CodexLog.usage(input: 100, output: 20)
    try #expect(parser.parse(CodexLog.tokenUsageRecord(request)) == nil)
    try #expect(parser.parse(CodexLog.turn()) == nil)

    try #expect(parser.parse(CodexLog.tokenUsageRecord(CodexLog.usage(input: 50, output: 10)))?.processedTokens == 60)
  }

  @Test
  func `malformed turn contexts do not reuse the previous model`() async throws {
    for context in [
      #"{"type":"turn_context"}"#,
      #"{"type":"turn_context","payload":{}}"#,
      #"{"type":"turn_context","payload":{"model":12}}"#,
      #"{"type":"turn_context","payload":{"model":""}}"#,
    ] {
      let request = CodexLog.usage(input: 100, output: 20)
      try workspace.write(
        [
          CodexLog.session(input: 100, output: 20, response: "before"),
          context,
          CodexLog.tokenUsageRecord(request, response: "invalid"),
          CodexLog.session(input: 50, output: 10, response: "after", model: "gpt-6-luna"),
        ].joined(separator: "\n"),
        to: workspace.codexSessions.appending(path: "session.jsonl"),
      )

      let report = await workspace.makePipeline().report(providers: [.codex])

      #expect(report.ingestion.malformedLines[.codex] == 1, "\(context)")
      #expect(report.ingestion.unpricedModels.isEmpty, "\(context)")
      #expect(report.ingestion.events[.codex] == 2, "\(context)")
      #expect(report.snapshot.todayTokens(.codex) == 180, "\(context)")
      #expect(
        report.snapshot.providers[.codex]?.periods[.today].total.cost.usd == Decimal(string: "0.00111"),
        "\(context)",
      )
    }
  }

  @Test
  func `codex uses the logged total tokens`() throws {
    var parser = try parserInTurn()
    let usage = CodexLog.usage(input: 100, output: 20).replacing(#""total_tokens":120"#, with: #""total_tokens":150"#)

    try #expect(parser.parse(CodexLog.tokenUsageRecord(usage))?.processedTokens == 150)
  }

  @Test
  func `codex rejects records missing a timestamp`() throws {
    var parser = try parserInTurn()
    let record = CodexLog.tokenUsageRecord(CodexLog.usage(input: 100, output: 20))
    let undated = record.replacing(#""timestamp":"\#(UsageFixture.timestampText)","#, with: "")

    #expect(throws: (any Error).self) { try parser.parse(undated) }
  }

  @Test
  func `codex bills turns at the thread speed under the turn model`() throws {
    var parser = try parserInTurn(model: "gpt-6.1-sol")
    let record = CodexLog.tokenUsageRecord(CodexLog.usage(input: 100, output: 20))

    for (turn, serviceTier, expectedUSD) in [
      ("fast", "priority", "0.0008"),
      ("ultrafast", "ultrafast", "0.0024"),
      ("standard", "default", "0.0004"),
      ("flex", "flex", "0.0002"),
      ("fast again", "priority", "0.0008"),
      ("unset", nil, "0.0004"),
    ] {
      try #expect(parser.parse(CodexLog.threadSettings(serviceTier: serviceTier)) == nil)
      try #expect(parser.parse(CodexLog.turnStarted()) == nil)
      try #expect(parser.parse(record)?.charge == .priced(usd: expectedUSD, model: "gpt-6.1-sol"), "\(turn)")
    }
  }

  @Test
  func `codex speed changes wait for the next turn`() throws {
    var parser = try parserInTurn(model: "gpt-6.2-sol")
    let record = CodexLog.tokenUsageRecord(CodexLog.usage(input: 100, output: 20))

    try #expect(parser.parse(CodexLog.threadSettings(serviceTier: "default")) == nil)
    try #expect(parser.parse(CodexLog.turnStarted()) == nil)
    try #expect(parser.parse(CodexLog.threadSettings(serviceTier: "priority")) == nil)
    try #expect(parser.parse(record)?.charge == .priced(usd: "0.0004", model: "gpt-6.2-sol"))
    try #expect(parser.parse(record)?.charge == .priced(usd: "0.0004", model: "gpt-6.2-sol"))

    try #expect(parser.parse(CodexLog.turnStarted()) == nil)
    try #expect(parser.parse(CodexLog.threadSettings(serviceTier: "default")) == nil)
    try #expect(parser.parse(record)?.charge == .priced(usd: "0.0008", model: "gpt-6.2-sol"))
  }

  @Test
  func `codex bills the first turn at settings logged after the turn starts`() throws {
    var parser = CodexUsageLogParser()
    let record = CodexLog.tokenUsageRecord(CodexLog.usage(input: 100, output: 20))

    try #expect(parser.parse(CodexLog.turnStarted()) == nil)
    try #expect(parser.parse(CodexLog.turn(model: "gpt-6.2-sol")) == nil)
    try #expect(parser.parse(CodexLog.threadSettings(serviceTier: "priority")) == nil)
    try #expect(parser.parse(record)?.charge == .priced(usd: "0.0008", model: "gpt-6.2-sol"))
  }

  @Test
  func `codex prices logged cache writes`() throws {
    var parser = try parserInTurn()
    let request = CodexLog.usage(input: 100, output: 20, cached: 10, cacheWrite: 30)
    let event = try parser.parse(CodexLog.tokenUsageRecord(request))

    #expect(event?.processedTokens == 120)
    try #expect(event?.charge == .priced(usd: "0.0010925", model: "gpt-5.6-sol"))
  }

  @Test
  func `codex rejects records with more cached than input tokens`() throws {
    var parser = try parserInTurn()
    let usage = CodexLog.usage(input: 100, output: 20, cached: 101)

    #expect(throws: (any Error).self) { try parser.parse(CodexLog.tokenUsageRecord(usage)) }
  }

  @Test
  func `codex reports unpriced models and unsupported cache writes`() throws {
    func charge(model: String, cacheWrite: Int = 0) throws -> UsageCharge? {
      var parser = try parserInTurn(model: model)
      let request = CodexLog.usage(input: 100, output: 20, cacheWrite: cacheWrite)
      return try parser.parse(CodexLog.tokenUsageRecord(request))?.charge
    }

    try #expect(charge(model: "unknown-model") == .unpriced("unknown-model"))
    try #expect(charge(model: "gpt-5.5", cacheWrite: 1) == .unpriced("gpt-5.5"))
    try #expect(charge(model: "gpt-5.5") == .priced(usd: "0.0011", model: "gpt-5.5"))
  }

  @Test
  func `codex charges match published rates`() throws {
    let short = CodexTokenUsage.stub(uncached: 100_000, cached: 100_000, cacheWrite: 50_000, output: 10_000)
    let atThreshold = CodexTokenUsage.stub(uncached: 272_000)
    let long = CodexTokenUsage.stub(uncached: 122_001, cached: 100_000, cacheWrite: 50_000, output: 10_000)
    let shortWithoutWrites = CodexTokenUsage.stub(uncached: 150_000, cached: 100_000, output: 10_000)
    let longWithoutWrites = CodexTokenUsage.stub(uncached: 172_001, cached: 100_000, output: 10_000)

    for (model, speed, tokens, expectedUSD) in [
      ("gpt-6.1-sol", CodexSpeed.standard, short, "0.435"),
      ("gpt-6.1-sol", .standard, long, "0.908004"),
      ("gpt-6.1-sol", .flex, long, "0.454002"),
      ("gpt-6.1-sol", .fast, long, "1.816008"),
      ("gpt-6.1-sol", .ultrafast, short, "2.61"),
      ("gpt-5.6-sol", .standard, atThreshold, "1.36"),
      ("gpt-5.5", .fast, shortWithoutWrites, "2.75"),
      ("gpt-5.4-mini", .standard, longWithoutWrites, "0.18150075"),
    ] {
      let expected = try UsageCharge.priced(usd: expectedUSD, model: .named(model))
      #expect(CodexUsagePricing.charge(model: .named(model), speed: speed, tokens: tokens) == expected, "\(speed)")
    }
  }

  @Test
  func `codex speeds a model does not offer cost the standard rate`() throws {
    let tokens = CodexTokenUsage.stub(uncached: 100_000)
    let expected = try UsageCharge.priced(usd: "0.8", model: "gpt-6.3-astra")

    #expect(CodexUsagePricing.charge(model: "gpt-6.3-astra", speed: .ultrafast, tokens: tokens) == expected)
  }

  @Test
  func `codex alias resolves to canonical model`() {
    let tokens = CodexTokenUsage.stub(uncached: 1)

    #expect(
      CodexUsagePricing.charge(model: "gpt-5.6", speed: .standard, tokens: tokens)
        == CodexUsagePricing.charge(model: "gpt-5.6-sol", speed: .standard, tokens: tokens)
    )
  }

  private let workspace: UsageTestWorkspace

  private func parserInTurn(model: String = "gpt-5.6-sol") throws -> CodexUsageLogParser {
    var parser = CodexUsageLogParser()
    _ = try parser.parse(CodexLog.turn(model: model))
    return parser
  }
}

extension CodexTokenUsage {
  fileprivate static func stub(
    uncached: UInt64,
    cached: UInt64 = 0,
    cacheWrite: UInt64 = 0,
    output: UInt64 = 0,
  ) -> Self {
    guard
      let usage = CodexTokenUsage(
        input: uncached + cached + cacheWrite,
        cachedInput: cached,
        cacheWrite: cacheWrite,
        output: output,
      )
    else {
      preconditionFailure("invalid codex usage fixture")
    }
    return usage
  }
}
