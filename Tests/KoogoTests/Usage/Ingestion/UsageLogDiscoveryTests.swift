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

    let report = await workspace.makePipeline().report()

    #expect(report.snapshot.todayTokens(.codex) == 120)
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
    #expect(report.ingestion.logRoots.first { $0.path == workspace.codexArchivedSessions.path }?.exists == false)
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
