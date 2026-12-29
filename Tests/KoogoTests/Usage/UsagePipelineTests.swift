import Foundation
import KoogoCore
import Testing

@testable import Usage

struct UsagePipelineTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `cold scan loads every file across parallel readers`() async throws {
    for index in 0..<19 {
      try workspace.write(
        CodexLog.session(input: 100, output: 20, response: "response-\(index)"),
        to: workspace.codexSessions.appending(path: "session-\(index).jsonl"),
      )
    }
    let pipeline = workspace.makePipeline()

    let report = await pipeline.report()

    #expect(report.ingestion.trackedFiles[.codex] == 19)
    #expect(report.ingestion.events[.codex] == 19)
    #expect(report.snapshot.todayTokens(.codex) == 2_280)
  }

  @Test
  func `unicode and reserved characters in log paths`() async throws {
    let log = workspace.codexSessions.appending(path: "项目 #100%/session ?.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: log)
    let pipeline = workspace.makePipeline()

    let report = await pipeline.report()

    #expect(report.ingestion.trackedFiles[.codex] == 1)
    #expect(report.snapshot.todayTokens(.codex) == 120)
  }

  @Test
  func `a disabled provider leaves scans, totals and comparisons until enabled again`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20, usageTimestamp: "2026-08-24T18:00:00.000Z"),
      to: workspace.codexSessions.appending(path: "yesterday.jsonl"),
    )
    try workspace.write(ClaudeLog.session(output: 40), to: workspace.claudeProjects.appending(path: "today.jsonl"))
    let pipeline = workspace.makePipeline()
    let all = await pipeline.report(providers: [.codex, .claude])
    let claudeOnly = await pipeline.report(providers: [.claude])
    let codexOnly = await pipeline.report(providers: [.codex])
    let restored = await pipeline.report(providers: [.codex, .claude])

    #expect(all.snapshot.summary.last7Days.current.processedTokens == 170)
    #expect(Set(claudeOnly.snapshot.providers.keys) == [.claude])
    #expect(claudeOnly.ingestion.trackedFiles == [.codex: 0, .claude: 1, .piAgent: 0])
    #expect(claudeOnly.snapshot.summary.last7Days.current.processedTokens == 50)
    #expect(claudeOnly.snapshot.summary.today.costChange == .increase(fraction: 1))
    #expect(codexOnly.snapshot.summary.today.costChange == .decrease(fraction: 1))
    #expect(restored.snapshot == all.snapshot)
  }

  @Test
  func `refresh moves rolling windows only at midnight`() async throws {
    for (index, timestamp) in [
      "2026-07-26T23:59:59.999Z",
      "2026-07-27T00:00:00.000Z",
      "2026-08-19T00:00:00.000Z",
      "2026-08-25T00:00:00.000Z",
    ].enumerated() {
      try workspace.write(
        CodexLog.session(input: 1 << index, output: 0, response: "boundary-\(index)", usageTimestamp: timestamp),
        to: workspace.codexSessions.appending(path: "boundary-\(index).jsonl"),
      )
    }
    let pipeline = workspace.makePipeline()
    let current = await pipeline.report()
    let lastMillisecond = try Date("2026-08-25T23:59:59.999Z", strategy: .iso8601)
    let evening = await pipeline.report(at: lastMillisecond)
    let midnight = try Date("2026-08-26T00:00:00Z", strategy: .iso8601)
    let refreshed = await pipeline.report(at: midnight)

    #expect(current.ingestion.events[.codex] == 3)
    #expect(current.snapshot.todayTokens(.codex) == 8)
    #expect(current.snapshot.providers[.codex]?.periods[.last7Days].total.processedTokens == 12)
    #expect(current.snapshot.providers[.codex]?.periods[.last30Days].total.processedTokens == 14)
    #expect(evening.snapshot == current.snapshot)
    #expect(refreshed.ingestion.events[.codex] == 2)
    #expect(refreshed.snapshot.providers[.codex]?.periods[.today].total == UsagePeriodSnapshot())
    #expect(refreshed.snapshot.providers[.codex]?.periods[.last7Days].total.processedTokens == 8)
    #expect(refreshed.snapshot.providers[.codex]?.periods[.last30Days].total.processedTokens == 12)
    #expect(refreshed.snapshot.summary.last7Days.costChange == .increase(fraction: 1))
  }

  @Test
  func `only unpriced models inside the history window are reported and none are counted`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20, response: "recent", model: "recent-unknown")
        + CodexLog.session(
          input: 100,
          output: 20,
          response: "old",
          model: "old-unknown",
          usageTimestamp: "2026-05-01T12:00:00.000Z",
        ),
      to: workspace.codexSessions.appending(path: "session.jsonl"),
    )

    let report = await workspace.makePipeline().report()

    #expect(report.snapshot.providers[.codex]?.periods[.last30Days].total == UsagePeriodSnapshot())
    #expect(report.ingestion.trackedFiles == [.codex: 1, .claude: 0, .piAgent: 0])
    #expect(report.ingestion.events == [.codex: 0, .claude: 0, .piAgent: 0])
    #expect(report.ingestion.unpricedModels == ["recent-unknown"])
  }

  private let workspace: UsageTestWorkspace
}
