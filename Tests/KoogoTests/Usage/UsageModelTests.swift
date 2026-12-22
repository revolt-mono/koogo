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
  func `refreshes during a run collapse into one with the latest providers and date`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20),
      to: workspace.codexSessions.appending(path: "session.jsonl"),
    )
    var date = UsageFixture.timestamp
    var starts = 0
    var duringFirstRun: (() -> Void)?
    let model = UsageModel(pipeline: workspace.makePipeline()) {
      starts += 1
      defer {
        duringFirstRun?()
        duringFirstRun = nil
      }
      return date
    }
    duringFirstRun = {
      date.addTimeInterval(86_400)
      model.refresh([.piAgent])
      model.refresh([.codex, .piAgent])
    }

    #expect(model.snapshot == nil)
    model.refresh(Provider.allCases)
    try await Poll.until { model.snapshot.map { Set($0.providers.keys) } == [.codex, .piAgent] }

    #expect(starts == 2)
    #expect(model.snapshot?.todayTokens(.codex) == 0)
    #expect(model.snapshot?.providers[.codex]?.periods[.last30Days].total.processedTokens == 120)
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
