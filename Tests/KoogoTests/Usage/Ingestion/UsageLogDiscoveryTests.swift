import Foundation
import KoogoCore
import Testing

@testable import Usage

struct UsageLogDiscoveryTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `cold scan ignores jsonl symlinks`() async throws {
    let target = workspace.root.appending(path: "target.log")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: target)
    try FileManager.default.createSymbolicLink(
      at: workspace.codexSessions.appending(path: "session.jsonl"),
      withDestinationURL: target,
    )
    let pipeline = workspace.makePipeline()

    let snapshot = await pipeline.report().snapshot

    #expect(snapshot.providers[.codex]?.periods[.last30Days].total == UsagePeriodSnapshot())
  }

  @Test
  func `symlinked log root is walked`() async throws {
    let target = workspace.root.appending(path: "sessions-target", directoryHint: .isDirectory)
    try workspace.write(CodexLog.session(input: 100, output: 20), to: target.appending(path: "session.jsonl"))
    try FileManager.default.removeItem(at: workspace.codexSessions)
    try FileManager.default.createSymbolicLink(at: workspace.codexSessions, withDestinationURL: target)
    let pipeline = workspace.makePipeline()

    let report = await pipeline.report()

    #expect(report.ingestion.trackedFiles[.codex] == 1)
    #expect(report.snapshot.todayTokens(.codex) == 120)
    let root = report.ingestion.logRoots.first { $0.path == workspace.codexSessions.path }
    #expect(root?.exists == true)

    try workspace.append(
      CodexLog.tokenUsageRecord(
        CodexLog.usage(input: 50, output: 10),
        response: "second",
      ) + "\n",
      to: target.appending(path: "session.jsonl"),
    )
    let appended = await pipeline.report()
    #expect(appended.snapshot.todayTokens(.codex) == 180)
  }

  @Test
  func `retargeted log root symlink is walked`() async throws {
    let first = workspace.root.appending(path: "first-target", directoryHint: .isDirectory)
    let second = workspace.root.appending(path: "second-target", directoryHint: .isDirectory)
    try workspace.write(CodexLog.session(input: 100, output: 20), to: first.appending(path: "session.jsonl"))
    try workspace.write(CodexLog.session(input: 40, output: 10), to: second.appending(path: "session.jsonl"))
    try FileManager.default.removeItem(at: workspace.codexSessions)
    try FileManager.default.createSymbolicLink(at: workspace.codexSessions, withDestinationURL: first)
    let pipeline = workspace.makePipeline()
    let initial = await pipeline.report()
    #expect(initial.snapshot.todayTokens(.codex) == 120)

    try FileManager.default.removeItem(at: workspace.codexSessions)
    try FileManager.default.createSymbolicLink(at: workspace.codexSessions, withDestinationURL: second)
    let retargeted = await pipeline.report()

    #expect(retargeted.snapshot.todayTokens(.codex) == 50)
  }

  @Test
  func `directories that appear move in or vanish later are followed`() async throws {
    let pipeline = workspace.makePipeline()
    _ = await pipeline.report()

    try workspace.write(
      ClaudeLog.session(output: 40),
      to: workspace.claudeProjects.appending(path: "project/session/subagents/agent.jsonl"),
    )
    let created = await pipeline.report()
    #expect(created.snapshot.todayTokens(.claude) == 50)

    let staging = workspace.root.appending(path: "staging", directoryHint: .isDirectory)
    try workspace.write(CodexLog.session(input: 100, output: 20), to: staging.appending(path: "2026/08/25/rollout.jsonl"))
    try FileManager.default.moveItem(
      at: staging.appending(path: "2026"),
      to: workspace.codexSessions.appending(path: "2026"),
    )
    let movedIn = await pipeline.report()
    #expect(movedIn.snapshot.todayTokens(.codex) == 120)

    try FileManager.default.removeItem(at: workspace.claudeProjects.appending(path: "project"))
    let removed = await pipeline.report()
    #expect(removed.snapshot.todayTokens(.claude) == 0)
  }

  @Test
  func `appearing log root refreshes the report`() async throws {
    let archived = workspace.codexArchivedSessions
    try FileManager.default.removeItem(at: archived)
    let pipeline = workspace.makePipeline()
    let missing = await pipeline.report()
    #expect(missing.ingestion.logRoots.first { $0.path == archived.path }?.exists == false)

    try FileManager.default.createDirectory(at: archived, withIntermediateDirectories: true)
    let appeared = await pipeline.report()

    #expect(appeared.ingestion.logRoots.first { $0.path == archived.path }?.exists == true)
  }

  @Test
  func `a directory that cannot be opened is reported while a missing root is not`() async throws {
    let locked = workspace.codexSessions.appending(path: "2026", directoryHint: .isDirectory)
    try workspace.write(CodexLog.session(input: 100, output: 20), to: locked.appending(path: "session.jsonl"))
    try FileManager.default.removeItem(at: workspace.codexArchivedSessions)
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }

    let report = await workspace.makePipeline().report()

    #expect(report.ingestion.unreadablePaths == [.codex: 1, .claude: 0, .piAgent: 0])
  }

  @Test
  func `hidden files and directories are not scanned`() async throws {
    try workspace.write(
      CodexLog.session(input: 100, output: 20, response: "cached"),
      to: workspace.codexSessions.appending(path: ".cache/a.jsonl"),
    )
    try workspace.write(
      CodexLog.session(input: 100, output: 20, response: "hidden"),
      to: workspace.codexSessions.appending(path: ".b.jsonl"),
    )
    let flagged = workspace.codexSessions.appending(path: "flagged.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20, response: "flagged"), to: flagged)
    #expect(chflags(flagged.path, UInt32(UF_HIDDEN)) == 0)
    let pipeline = workspace.makePipeline()

    let report = await pipeline.report()

    #expect(report.ingestion.trackedFiles[.codex] == 0)
  }

  private let workspace: UsageTestWorkspace
}
