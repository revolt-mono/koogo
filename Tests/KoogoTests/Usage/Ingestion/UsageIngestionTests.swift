import Foundation
import KoogoCore
import Testing

@testable import Usage

struct UsageIngestionTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `refresh counts lines appended through an open handle`() async throws {
    let log = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: log)
    let pipeline = workspace.makePipeline()
    _ = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)

    let writer = try workspace.openWriter(to: log)
    defer { try? writer.close() }
    let second = CodexLog.tokenUsageRecord(
      CodexLog.usage(input: 50, output: 10),
      response: "second",
    )
    try writer.write(contentsOf: Data((second + "\n").utf8))
    let appended = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(appended.snapshot.todayTokens(.codex) == 180)

    let third = CodexLog.tokenUsageRecord(CodexLog.usage(input: 20, output: 5), response: "third")
    try writer.write(contentsOf: Data(third.prefix(third.count / 2).utf8))
    let partial = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(partial.snapshot.todayTokens(.codex) == 180)

    try writer.write(contentsOf: Data((third.dropFirst(third.count / 2) + "\n").utf8))
    let completed = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(completed.snapshot.todayTokens(.codex) == 205)
  }

  @Test
  func `refresh follows logs resumed through an open handle after leaving the window`() async throws {
    let log = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(
      CodexLog.session(input: 100, output: 20),
      to: log,
      modificationDate: UsageFixture.timestamp.addingTimeInterval(-40 * 86_400),
    )
    let pipeline = workspace.makePipeline()
    let dormant = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(dormant.ingestion.trackedFiles[.codex] == 0)

    let writer = try workspace.openWriter(to: log)
    defer { try? writer.close() }
    let second = CodexLog.tokenUsageRecord(
      CodexLog.usage(input: 50, output: 10),
      response: "second",
    )
    try writer.write(contentsOf: Data((second + "\n").utf8))
    let resumed = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)

    #expect(resumed.ingestion.trackedFiles[.codex] == 1)
    #expect(resumed.snapshot.todayTokens(.codex) == 180)
  }

  @Test
  func `archive copy does not double count and replacement drops removed events`() async throws {
    let active = workspace.codexSessions.appending(path: "session.jsonl")
    let contents = CodexLog.session(input: 100, output: 20)
    try workspace.write(contents, to: active)
    let pipeline = workspace.makePipeline()
    _ = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)

    let archived = workspace.codexArchivedSessions.appending(path: "session.jsonl")
    try workspace.write(contents, to: archived)
    let copied = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(copied.snapshot.todayTokens(.codex) == 120)

    try workspace.write(CodexLog.session(input: 40, output: 10, response: "replacement"), to: active)
    try FileManager.default.removeItem(at: archived)
    let replaced = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(replaced.snapshot.todayTokens(.codex) == 50)
  }

  @Test
  func `an exact tie across roots keeps the first path even when only the other file changes`() async throws {
    let archived = workspace.codexArchivedSessions.appending(path: "archived.jsonl")
    let active = workspace.codexSessions.appending(path: "active.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20, model: "gpt-5.6-terra"), to: archived)
    let pipeline = workspace.makePipeline()

    for model in ["gpt-5.6-sol", "gpt-5.6-luna"] {
      try workspace.write(CodexLog.session(input: 100, output: 20, model: model), to: active)
      let report = await pipeline.run(at: UsageFixture.timestamp, providers: [.codex])
      #expect(report.ingestion.events[.codex] == 1)
      #expect(report.snapshot.providers[.codex]?.periods[.today].models.map(\.id) == ["gpt-5.6-terra"])
    }
  }

  @Test
  func `codex fork replay counts once at the parent time`() async throws {
    let parentRequest = CodexLog.usage(input: 100, output: 20)
    try workspace.write(
      [
        CodexLog.meta(),
        CodexLog.turn(),
        CodexLog.tokenUsageRecord(parentRequest, at: "2026-08-24T12:00:00.000Z"),
        "",
      ].joined(separator: "\n"),
      to: workspace.codexSessions.appending(path: "parent.jsonl"),
    )
    try workspace.write(
      [
        CodexLog.meta(),
        CodexLog.turn(),
        CodexLog.tokenUsageRecord(parentRequest, at: "2026-08-25T12:00:00.000Z"),
        CodexLog.tokenUsageRecord(
          CodexLog.usage(input: 40, output: 10),
          response: "fork",
          at: "2026-08-25T12:00:00.000Z",
        ),
        "",
      ].joined(separator: "\n"),
      to: workspace.codexSessions.appending(path: "fork.jsonl"),
    )

    let snapshot = await workspace.makePipeline().run(at: UsageFixture.timestamp, providers: Provider.allCases).snapshot

    #expect(snapshot.todayTokens(.codex) == 50)
    #expect(snapshot.providers[.codex]?.periods[.last30Days].total.processedTokens == 170)
  }

  @Test
  func `same size rewrite with new modification date is reread`() async throws {
    let log = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: log)
    let pipeline = workspace.makePipeline()
    _ = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)

    try workspace.write(
      CodexLog.session(input: 300, output: 40),
      to: log,
      modificationDate: UsageFixture.timestamp.addingTimeInterval(1),
    )
    let rewritten = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)

    #expect(rewritten.snapshot.todayTokens(.codex) == 340)
  }

  @Test
  func `file last written before history window is skipped until appended`() async throws {
    let log = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: log)
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSince1970: 0)],
      ofItemAtPath: log.path,
    )
    let pipeline = workspace.makePipeline()

    let skipped = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(skipped.ingestion.trackedFiles[.codex] == 0)
    #expect(skipped.snapshot.providers[.codex]?.periods[.today].total == UsagePeriodSnapshot())

    try workspace.append(
      CodexLog.tokenUsageRecord(
        CodexLog.usage(input: 50, output: 10),
        response: "second",
        at: "2026-08-25T13:00:00.000Z",
      ) + "\n",
      to: log,
    )
    let appended = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(appended.snapshot.todayTokens(.codex) == 180)
  }

  @Test
  func `unpriced models outside the history window are not reported`() async throws {
    let log = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(
      CodexLog.session(
        input: 100,
        output: 20,
        model: "unknown-model",
        usageTimestamp: "2026-05-01T12:00:00.000Z",
      ),
      to: log,
    )
    let pipeline = workspace.makePipeline()

    let report = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)

    #expect(report.ingestion.trackedFiles == [.codex: 1, .claude: 0, .piAgent: 0])
    #expect(report.ingestion.unpricedModels == [])
  }

  @Test
  func `report counts malformed records but not other record kinds`() async throws {
    let request = CodexLog.usage(input: 100, output: 20)
    try workspace.write(
      [
        CodexLog.meta(),
        CodexLog.turn(),
        CodexLog.tokenUsageRecord(request)
          .replacing(#""usage":\#(request),"#, with: ""),
        CodexLog.tokenUsageRecord(request),
        "",
      ].joined(separator: "\n"),
      to: workspace.codexSessions.appending(path: "session.jsonl"),
    )
    let progress = #"{"type":"progress","data":{"message":{"type":"assistant","message":{"usage":{}}}}}"#
    try workspace.write(
      progress + "\n" + ClaudeLog.session(output: 40),
      to: workspace.claudeProjects.appending(path: "project/session.jsonl"),
    )

    let report = await workspace.makePipeline().run(at: UsageFixture.timestamp, providers: Provider.allCases)

    #expect(report.ingestion.malformedLines == [.codex: 1, .claude: 0, .piAgent: 0])
    #expect(report.snapshot.todayTokens(.codex) == 120)
    #expect(report.snapshot.todayTokens(.claude) == 50)
  }

  @Test
  func `history window moving backward rescans older events`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20, response: "august"),
      to: workspace.codexSessions.appending(path: "august.jsonl"),
    )
    try workspace.write(
      CodexLog.session(input: 200, output: 40, response: "older", usageTimestamp: "2026-07-26T23:59:59.999Z"),
      to: workspace.codexSessions.appending(path: "older.jsonl"),
    )
    let pipeline = workspace.makePipeline()
    let august = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(august.ingestion.events[.codex] == 1)

    let previousDay = try Date("2026-08-24T23:59:59.999Z", strategy: .iso8601)
    let rescanned = await pipeline.run(at: previousDay, providers: Provider.allCases)

    #expect(rescanned.ingestion.events[.codex] == 2)
    #expect(rescanned.snapshot.providers[.codex]?.periods[.last30Days].total.processedTokens == 240)
  }

  @Test
  func `copies across the window start count the same after sliding as from a cold scan`() async throws {
    let earlier = "2026-07-27T12:00:00.000Z"
    let later = "2026-07-28T12:00:00.000Z"
    try workspace.write(
      CodexLog.session(input: 100, output: 20, response: "repeated", usageTimestamp: earlier)
        + CodexLog.tokenUsageRecord(CodexLog.usage(input: 100, output: 20), response: "repeated", at: later) + "\n",
      to: workspace.codexSessions.appending(path: "repeated.jsonl"),
    )
    try workspace.write(
      CodexLog.session(input: 300, output: 60, response: "forked", usageTimestamp: earlier),
      to: workspace.codexSessions.appending(path: "parent.jsonl"),
    )
    try workspace.write(
      CodexLog.session(input: 300, output: 60, response: "forked", usageTimestamp: later),
      to: workspace.codexSessions.appending(path: "fork.jsonl"),
    )
    let nextDay = try Date("2026-08-26T12:00:00Z", strategy: .iso8601)
    let pipeline = workspace.makePipeline()
    let inside = await pipeline.run(at: UsageFixture.timestamp, providers: Provider.allCases)
    #expect(inside.snapshot.providers[.codex]?.periods[.last30Days].total.processedTokens == 480)

    let slid = await pipeline.run(at: nextDay, providers: Provider.allCases)
    let cold = await workspace.makePipeline().run(at: nextDay, providers: Provider.allCases)

    #expect(slid.snapshot.providers[.codex]?.periods[.last30Days].total.processedTokens == 360)
    #expect(cold.snapshot == slid.snapshot)
  }

  private let workspace: UsageTestWorkspace
}
