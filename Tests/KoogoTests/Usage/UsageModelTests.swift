import Foundation
import KoogoCore
import Testing

@testable import Usage

@MainActor
struct UsageModelTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `queued refresh uses the injected date`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20),
      to: workspace.codexSessions.appending(path: "session.jsonl"),
    )
    var date = UsageFixture.timestamp
    let model = UsageModel(pipeline: workspace.makePipeline()) { date }

    #expect(model.snapshot == nil)
    model.refresh(Provider.allCases)
    date.addTimeInterval(86_400)
    model.refresh(Provider.allCases)

    try await Poll.until { model.snapshot?.todayTokens(.codex) == 0 }
    #expect(model.snapshot?.providers[.codex]?.periods[.last30Days].total.processedTokens == 120)
  }

  @Test
  func `a burst of refreshes keeps only the latest queued provider set`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20),
      to: workspace.codexSessions.appending(path: "session.jsonl"),
    )
    var starts = 0
    let model = UsageModel(pipeline: workspace.makePipeline()) {
      starts += 1
      return UsageFixture.timestamp
    }

    model.refresh(Provider.allCases)
    model.refresh([.piAgent])
    model.refresh([.claude, .piAgent])
    try await Poll.until { model.snapshot?.providers[.claude] != nil && model.snapshot?.providers[.codex] == nil }

    let snapshot = try #require(model.snapshot)
    #expect(starts == 2)
    #expect(Set(snapshot.providers.keys) == [.claude, .piAgent])
    #expect(snapshot.summary.today.current.processedTokens == 0)
  }

  @Test
  func `refresh skips providers without home until they appear`() async throws {
    let piHome = workspace.home(of: .piAgent)
    try FileManager.default.removeItem(at: piHome)
    let model = UsageModel(pipeline: workspace.makePipeline(), now: { UsageFixture.timestamp })

    model.refresh(Provider.allCases)
    try await Poll.until { model.snapshot != nil }
    #expect(model.snapshot.map { Set($0.providers.keys) } == [.codex, .claude])

    try FileManager.default.createDirectory(at: piHome, withIntermediateDirectories: true)
    model.refresh(Provider.allCases)
    try await Poll.until { model.snapshot?.providers[.piAgent] != nil }
    #expect(model.snapshot.map { Set($0.providers.keys) } == Set(Provider.allCases))
  }

  private let workspace: UsageTestWorkspace
}
