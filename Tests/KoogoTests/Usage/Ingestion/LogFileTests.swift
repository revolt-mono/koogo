import Foundation
import KoogoCore
import Testing

@testable import Usage

struct LogFileTests {
  init() throws {
    workspace = try UsageTestWorkspace()
  }

  @Test
  func `append that cannot be read is read once it can be`() async throws {
    let log = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: log)
    let pipeline = workspace.makePipeline()
    _ = await pipeline.report()
    try workspace.append(
      CodexLog.tokenUsageRecord(
        CodexLog.usage(input: 50, output: 10),
        response: "second",
        at: "2026-08-25T13:00:00.000Z",
      ) + "\n",
      to: log,
    )

    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: log.path)
    let unreadable = await pipeline.report()
    #expect(unreadable.ingestion.trackedFiles[.codex] == 0)
    #expect(unreadable.ingestion.unreadablePaths == [.codex: 1, .claude: 0, .piAgent: 0])

    try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: log.path)
    let readable = await pipeline.report()
    #expect(readable.ingestion.events[.codex] == 2)
    #expect(readable.ingestion.unreadablePaths[.codex] == 0)
  }

  @Test
  func `compressed rollouts are read like plain logs`() async throws {
    try workspace.write(CodexLog.compressedSession, to: workspace.codexSessions.appending(path: "session.jsonl.zst"))
    try workspace.write(
      Data("not a zstd frame".utf8),
      to: workspace.codexArchivedSessions.appending(path: "broken.jsonl.zst"),
    )

    let report = await workspace.makePipeline().report()

    #expect(report.ingestion.trackedFiles[.codex] == 2)
    #expect(report.ingestion.events[.codex] == 1)
    #expect(report.ingestion.malformedLines == [.codex: 1, .claude: 0, .piAgent: 0], "the damaged archive is reported")
    #expect(report.snapshot.todayTokens(.codex) == 120)
  }

  @Test
  func `compression replacing a plain rollout keeps its events once`() async throws {
    let plain = workspace.codexSessions.appending(path: "session.jsonl")
    try workspace.write(CodexLog.session(input: 100, output: 20), to: plain)
    let pipeline = workspace.makePipeline()
    _ = await pipeline.report()

    try workspace.write(CodexLog.compressedSession, to: workspace.codexSessions.appending(path: "session.jsonl.zst"))
    let both = await pipeline.report()
    #expect(both.snapshot.todayTokens(.codex) == 120)

    try FileManager.default.removeItem(at: plain)
    let compressed = await pipeline.report()
    #expect(compressed.snapshot.todayTokens(.codex) == 120)
  }

  @Test
  func `lines spanning decoded chunks are delivered whole`() async throws {
    let padding = String(repeating: "x", count: 1 << 20)
    let text = "{\"type\":\"ignored\",\"padding\":\"\(padding)\"}\n" + CodexLog.session(input: 100, output: 20)
    let url = workspace.codexSessions.appending(path: "padded.jsonl.zst")
    try workspace.write(Data.zstdFrame(of: text), to: url)

    let report = await workspace.makePipeline().report()

    #expect(report.ingestion.events[.codex] == 1)
    #expect(report.ingestion.malformedLines[.codex] == 0)
  }

  private let workspace: UsageTestWorkspace
}
