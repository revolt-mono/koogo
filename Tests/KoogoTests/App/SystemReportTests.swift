import Foundation
import Synchronization
import Testing

@testable import Koogo
@testable import Quota

struct SystemReportTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `report describes usage pipeline and quota outcome`() async throws {
    let quotaWorkspace = CodexQuotaTestWorkspace(root: try scratch.makeTemporaryDirectory())

    try workspace.write(
      CodexLog.session(input: 100, output: 20),
      to: workspace.codexSessions.appending(path: "session.jsonl"),
    )

    let missingExecutables = QuotaSources.missingExecutables
    let data = try await SystemReport.generate(
      pipeline: workspace.makePipeline(),
      quotaSources: QuotaSources(
        codex: CodexQuotaSource(tool: CommandLineTool(candidates: [try quotaWorkspace.makeAppServer()])),
        claude: missingExecutables.claude,
      ),
      at: UsageFixture.timestamp,
    )
    let report = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

    #expect(report["generatedAt"] as? String == "2026-08-25T18:00:00Z")
    let usage = try #require(report["usage"] as? [String: Any])
    let ingestion = try #require(usage["ingestion"] as? [String: Any])
    #expect(ingestion["trackedFiles"] as? [String: Int] == ["codex": 1, "claude": 0, "piAgent": 0])
    #expect(ingestion["events"] as? [String: Int] == ["codex": 1, "claude": 0, "piAgent": 0])
    #expect(ingestion["unpricedModels"] as? [String] == [])
    let logRoots = try #require(ingestion["logRoots"] as? [[String: Any]])
    #expect(logRoots.count == 4)
    #expect(logRoots.allSatisfy { $0["exists"] as? Bool == true })

    let quota = try #require(report["quota"] as? [String: Any])
    let codex = try #require(quota["codex"] as? [String: Any])
    #expect(codex["state"] as? String == "available")
    let claude = try #require(quota["claude"] as? [String: Any])
    #expect(claude["state"] as? String == "unavailable")
    #expect(claude["reason"] as? String == "binaryNotFound")
    #expect(claude["snapshot"] == nil)
  }

  @Test(arguments: [ProviderUpstreamAccess.Denial.restrictedRegion, .unknownRegion])
  func `a region change stops every report provider and rejects a reset before launch`(
    denial: ProviderUpstreamAccess.Denial
  ) async throws {
    let cli = CodexQuotaTestWorkspace(root: try scratch.makeTemporaryDirectory())
    let currentDenial = Mutex<ProviderUpstreamAccess.Denial?>(nil)
    let access = ProviderUpstreamAccess { currentDenial.withLock { $0 } }
    let tool = try CommandLineTool(candidates: [cli.makeAppServer()], access: access)
    let sources = QuotaSources(
      codex: CodexQuotaSource(tool: tool),
      claude: ClaudeQuotaSource(tool: tool),
    )

    let snapshot = try #require(await sources.codex.load().snapshot)
    let credit = try #require(snapshot.resetCredits?.credits?.first)
    try FileManager.default.removeItem(at: cli.argumentsFile)
    currentDenial.withLock { $0 = denial }

    let result = await sources.codex.consume(CodexQuotaResetAttempt(credit: credit, idempotencyKey: UUID()))
    #expect(result == .failure(.rejected(.upstreamDenied(denial))))
    let data = try await SystemReport.generate(
      pipeline: workspace.makePipeline(),
      quotaSources: sources,
      at: UsageFixture.timestamp,
    )
    let report = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    let quota = try #require(report["quota"] as? [String: [String: String]])
    let paused = ["state": "paused", "reason": denial.rawValue]
    #expect(quota == ["codex": paused, "claude": paused])
    #expect(!FileManager.default.fileExists(atPath: cli.argumentsFile.path))

    currentDenial.withLock { $0 = nil }
    #expect(await sources.codex.load() == .available(snapshot))
  }

  private let workspace: UsageTestWorkspace

  private let scratch = Scratch()
}
