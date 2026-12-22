import Foundation
import KoogoCore
import Testing

@testable import Usage

struct PiUsageTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `parser uses logged usage and names the model`() throws {
    var parser = PiUsageLogParser()
    for record in [PiLog.sessionHeader, PiLog.thinking(id: "high", parentID: nil, level: "high"), PiLog.user] {
      try #expect(parser.parse(record) == nil)
    }
    let event = try #require(
      parser.parse(
        PiLog.assistant(
          id: "first",
          parentID: "user",
          model: "model-a",
          usage: PiLog.usage(input: 40, output: 20, cacheRead: 30, cacheWrite: 10, cost: "0.125"),
        )
      )?.event
    )

    #expect(event.record.timestamp == UsageFixture.timestamp)
    #expect(event.record.processedTokens == 100)
    #expect(event.record.cost.usd == Decimal(string: "0.125"))
    #expect(event.record.model == .routed(provider: "provider", model: "model-a"))
    let free = PiLog.assistant(id: "free", parentID: "first", model: "model-a", usage: PiLog.usage(input: 0, cost: "0"))
    try #expect(parser.parse(free) == nil)
  }

  @Test
  func `parser includes auxiliary usage without a model`() throws {
    var parser = PiUsageLogParser()
    _ = try parser.parse(PiLog.sessionHeader)
    let records = [
      """
      {"type":"message","id":"tool","parentId":null,"timestamp":"2026-08-25T12:00:00.000Z","message":{"role":"toolResult","timestamp":1787680800000,"usage":\(PiLog.usage(input: 10, cost: "0.01"))}}
      """,
      """
      {"type":"compaction","id":"compaction","parentId":"tool","timestamp":"2026-08-25T12:00:00.000Z","usage":\(PiLog.usage(input: 20, cost: "0.02"))}
      """,
      """
      {"type":"branch_summary","id":"summary","parentId":"compaction","timestamp":"2026-08-25T12:00:00.000Z","usage":\(PiLog.usage(input: 30, cost: "0.03"))}
      """,
    ]
    let events = try records.map { try #require(parser.parse($0)?.event) }

    #expect(events.map(\.record.processedTokens) == [10, 20, 30])
    #expect(events.allSatisfy { $0.record.model == nil })
    #expect(events.map(\.record.cost.usd).reduce(0, +) == Decimal(string: "0.06"))
  }

  @Test
  func `parser bills usage entries under their model`() throws {
    var parser = PiUsageLogParser()
    let warm = """
      {"type":"usage","id":"warm","parentId":"first","timestamp":"2026-08-25T12:00:00.000Z","kind":"cache_warm","provider":"provider","model":"model-b","usage":\(PiLog.usage(input: 1, cacheRead: 90, cost: "0.009"))}
      """
    let event = try #require(parser.parse(warm)?.event)

    #expect(event.record.processedTokens == 91)
    #expect(event.record.cost.usd == Decimal(string: "0.009"))
    #expect(event.record.model == .routed(provider: "provider", model: "model-b"))
  }

  @Test
  func `parser keeps the cost of a reply with a blank provider or model`() throws {
    var parser = PiUsageLogParser()
    let reply = PiLog.assistant(id: "reply", parentID: nil, model: "model-a", usage: PiLog.usage(input: 1, cost: "0.01"))

    for name in ["provider", "model-a"] {
      let record = try #require(parser.parse(reply.replacing(":\"\(name)\"", with: ":\"\""))?.event).record
      #expect(record.cost.usd == Decimal(string: "0.01"), "\(name)")
      #expect(record.model == nil, "\(name)")
    }
  }

  @Test
  func `parser uses provider total tokens`() throws {
    var parser = PiUsageLogParser()
    let log = """
      {"type":"compaction","id":"compaction","parentId":null,"timestamp":"2026-08-25T12:00:00.000Z","usage":{"input":10,"output":20,"cacheRead":30,"cacheWrite":40,"totalTokens":125,"cost":{"total":1}}}
      """

    try #expect(parser.parse(log)?.event?.record.processedTokens == 125)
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
  func `catalog prefers custom names and overrides over stored names`() throws {
    try writeModelCatalog()

    let catalog = PiModelCatalog(home: workspace.home(of: .piAgent))

    let names = ["model-a", "model-b", "unnamed", "unknown"].map {
      catalog.name(of: .routed(provider: "provider", model: $0))
    }
    #expect(names == ["Readable Model A", "Preferred Model B", "unnamed", nil])
  }

  @Test
  func `pipeline uses logged costs and model names`() async throws {
    try writeModelCatalog()
    let contents = PiLog.session
    try workspace.write(contents, to: workspace.piSessions.appending(path: "project/session.jsonl"))
    try workspace.write(contents, to: workspace.piSessions.appending(path: "copy/session.jsonl"))
    let snapshot = await workspace.makePipeline().report().snapshot

    #expect(snapshot.todayTokens(.piAgent) == 210)
    #expect(snapshot.providers[.piAgent]?.periods[.today].total.cost.usd == Decimal(string: "0.21"))
    let models = try #require(snapshot.providers[.piAgent]?.periods[.today].models)
    #expect(models.map(\.id) == [
      nil,
      .routed(provider: "provider", model: "model-a"),
      .routed(provider: "provider", model: "model-b"),
    ])
    #expect(models.map(\.modelName) == ["Unattributed", "Readable Model A", "Preferred Model B"])
    #expect(models.map(\.usage.processedTokens) == [150, 30, 30])
    #expect(models.map(\.usage.cost.usd) == [Decimal(string: "0.15"), Decimal(string: "0.03"), Decimal(string: "0.03")])
  }

  @Test
  func `pipeline refreshes model names when the catalog changes`() async throws {
    try workspace.write(
      PiLog.session,
      to: workspace.piSessions.appending(path: "session.jsonl"),
    )
    try workspace.write(
      """
      {"provider":{"models":[{"id":"model-a","name":"Initial Name"}]}}
      """,
      to: workspace.home(of: .piAgent).appending(path: "models-store.json"),
    )
    let pipeline = workspace.makePipeline()
    let initial = await pipeline.report().snapshot
    #expect(initial.providers[.piAgent]?.periods[.today].models[1].modelName == "Initial Name")

    try workspace.write(
      """
      {"provider":{"models":[{"id":"model-a","name":"Updated Name"}]}}
      """,
      to: workspace.home(of: .piAgent).appending(path: "models-store.json"),
    )
    let updated = await pipeline.report().snapshot

    #expect(updated.providers[.piAgent]?.periods[.today].models[1].modelName == "Updated Name")
  }

  @Test
  func `cached catalog reflects malformed deleted and recreated files`() async throws {
    try writeModelCatalog()
    try workspace.write(PiLog.session, to: workspace.piSessions.appending(path: "session.jsonl"))
    let home = workspace.home(of: .piAgent)
    let custom = home.appending(path: "models.json")
    let store = home.appending(path: "models-store.json")
    let pipeline = workspace.makePipeline()
    let initial = await pipeline.report().snapshot
    #expect(initial.providers[.piAgent]?.periods[.today].models[1].modelName == "Readable Model A")

    try workspace.write("{invalid", to: custom)
    let malformed = await pipeline.report().snapshot
    #expect(malformed.providers[.piAgent]?.periods[.today].models[1].modelName == "Cached Model A")

    try FileManager.default.removeItem(at: custom)
    try FileManager.default.removeItem(at: store)
    let deleted = await pipeline.report().snapshot
    #expect(deleted.providers[.piAgent]?.periods[.today].models[1].modelName == "model-a")

    try writeModelCatalog()
    let restored = await pipeline.report().snapshot
    #expect(restored == initial)
  }

  @Test
  func `pipeline deduplicates fork history during cold and incremental scans`() async throws {
    try workspace.write(PiLog.session, to: workspace.piSessions.appending(path: "original.jsonl"))
    let pipeline = workspace.makePipeline()

    let original = await pipeline.report().snapshot
    #expect(original.todayTokens(.piAgent) == 210)

    let forkHeader = PiLog.sessionHeader.replacing(
      "\"id\":\"session\"",
      with: "\"id\":\"fork\",\"parentSession\":\"original.jsonl\"",
    )
    let fork =
      PiLog.session.replacing(PiLog.sessionHeader, with: forkHeader)
        + PiLog.assistant(
          id: "fork-only",
          parentID: "summary",
          model: "model-a",
          usage: PiLog.usage(input: 70, cost: "0.07"),
        )
        + "\n"
    try workspace.write(fork, to: workspace.piSessions.appending(path: "fork.jsonl"))

    let incremental = await pipeline.report().snapshot
    let cold = await workspace.makePipeline().report().snapshot
    for snapshot in [incremental, cold] {
      #expect(snapshot.todayTokens(.piAgent) == 280)
      #expect(snapshot.providers[.piAgent]?.periods[.today].total.cost.usd == Decimal(string: "0.28"))
    }
  }

  @Test
  func `pipeline keeps unrelated sessions that reuse an entry id`() async throws {
    let usage = PiLog.usage(input: 10, cost: "0.01")
    try workspace.write(
      PiLog.assistant(id: "shared", parentID: nil, model: "model-a", usage: usage) + "\n",
      to: workspace.piSessions.appending(path: "first.jsonl"),
    )
    try workspace.write(
      PiLog.assistant(
        id: "shared",
        parentID: nil,
        model: "model-a",
        usage: usage,
        requestedAt: UsageFixture.timestamp.addingTimeInterval(-60),
      ) + "\n",
      to: workspace.piSessions.appending(path: "second.jsonl"),
    )

    let snapshot = await workspace.makePipeline().report(providers: [.piAgent]).snapshot

    #expect(snapshot.todayTokens(.piAgent) == 20)
  }

  @Test
  func `slashes in provider and model names keep their routes apart`() async throws {
    let usage = PiLog.usage(input: 10, cost: "0.01")
    let lines = [("acme/proxy", "gpt"), ("acme", "proxy/gpt")].map { provider, model in
      PiLog.assistant(id: model, parentID: nil, model: model, usage: usage)
        .replacing(#""provider":"provider""#, with: #""provider":"\#(provider)""#)
    }
    try workspace.write(lines.joined(separator: "\n") + "\n", to: workspace.piSessions.appending(path: "session.jsonl"))

    let snapshot = await workspace.makePipeline().report(providers: [.piAgent]).snapshot

    #expect(snapshot.providers[.piAgent]?.periods[.today].models.map(\.modelName) == ["proxy/gpt", "gpt"])
  }

  @Test
  func `pi records in any layout pass through until a billed reply`() throws {
    var parser = PiUsageLogParser()
    let records = [
      #"{"type":"session","version":3,"id":"session","timestamp":"2026-08-25T11:00:00.000Z"}"#,
      PiLog.thinking(id: "high", parentID: nil, level: "high"),
      #"{"type":"model_change","id":"model","parentId":"high","timestamp":"2026-08-25T11:40:00.000Z"}"#,
      #"{"id":"reordered","parentId":"model","type":"custom","timestamp":"2026-08-25T11:41:00.000Z"}"#,
      """
      {"type":"message","id":"us\\u0065r","parentId":"reordered","timestamp":"2026-08-25T11:45:00.000Z","message":{"role":"user","content":[]}}
      """,
      """
      {"type":"message","id":"tool","parentId":"user","timestamp":"2026-08-25T11:46:00.000Z","message":{"role":"toolResult","content":[]}}
      """,
    ]
    for record in records {
      try #expect(parser.parse(record) == nil)
    }

    let event = try #require(
      parser.parse(
        PiLog.assistant(id: "reply", parentID: "tool", model: "model-a", usage: PiLog.usage(input: 10, cost: "0.01"))
      )?.event
    )

    #expect(event.record.model == .routed(provider: "provider", model: "model-a"))
  }

  private let workspace: UsageTestWorkspace

  private func writeModelCatalog() throws {
    let piHome = workspace.home(of: .piAgent)
    try workspace.write(
      """
      {"provider":{"models":[{"id":"model-a","name":"Cached Model A"},{"id":"model-b","name":"Model B"},{"id":"unnamed","name":"Stored Name"}]}}
      """,
      to: piHome.appending(path: "models-store.json"),
    )
    try workspace.write(
      """
      \u{FEFF}{
        // pi accepts comments and trailing commas in models.json.
        "providers": {
          "provider": {
            "apiKey": "ignored",
            "models": [
              {"id": "model-a", "name": "Readable Model A"},
              {"id": "unnamed"},
            ],
            "modelOverrides": {
              "model-b": {"name": "Preferred Model B"},
            },
          },
        },
      }
      """,
      to: piHome.appending(path: "models.json"),
    )
  }
}

extension PiLog {
  fileprivate static let sessionHeader = """
    {"type":"session","version":3,"id":"session","timestamp":"2026-08-25T11:00:00.000Z","cwd":"/tmp"}
    """

  fileprivate static let user = """
    {"type":"message","id":"user","parentId":"high","timestamp":"2026-08-25T11:45:00.000Z","message":{"role":"user","content":[],"timestamp":1787680700000}}
    """

  fileprivate static var session: String {
    [
      sessionHeader,
      thinking(id: "high", parentID: nil, level: "high"),
      assistant(id: "first", parentID: "high", model: "model-a", usage: usage(input: 10, cost: "0.01")),
      assistant(id: "second", parentID: "first", model: "model-a", usage: usage(input: 20, cost: "0.02")),
      thinking(id: "low", parentID: "second", level: "low"),
      assistant(id: "third", parentID: "low", model: "model-b", usage: usage(input: 30, cost: "0.03")),
      """
      {"type":"message","id":"tool","parentId":"third","timestamp":"2026-08-25T12:00:00.000Z","message":{"role":"toolResult","timestamp":1787680800000,"usage":\(usage(input: 40, cost: "0.04"))}}
      """,
      """
      {"type":"compaction","id":"compaction","parentId":"tool","timestamp":"2026-08-25T12:00:00.000Z","usage":\(usage(input: 50, cost: "0.05"))}
      """,
      """
      {"type":"branch_summary","id":"summary","parentId":"compaction","timestamp":"2026-08-25T12:00:00.000Z","usage":\(usage(input: 60, cost: "0.06"))}
      """,
      "",
    ].joined(separator: "\n")
  }

  fileprivate static func thinking(id: String, parentID: String?, level: String) -> String {
    let parent = parentID.map { "\"\($0)\"" } ?? "null"
    return """
      {"type":"thinking_level_change","id":"\(id)","parentId":\(parent),"timestamp":"2026-08-25T11:30:00.000Z","thinkingLevel":"\(level)"}
      """
  }
}
