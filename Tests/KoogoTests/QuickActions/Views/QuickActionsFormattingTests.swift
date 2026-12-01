import Testing

@testable import Koogo

struct QuickActionsFormattingTests {
  @Test
  func `lingering apps summarize process names per app`() throws {
    let apps = LingeringApps([
      try #require(LingeringApp.stub("Cursor", processes: [(7, "cursor-agent"), (8, "chrome_crashpad_handler")])),
      try #require(LingeringApp.stub("Terminal", processes: [(9, "zsh"), (10, "zsh")])),
    ])

    #expect(apps?.summary == "Cursor (chrome_crashpad_handler, cursor-agent), Terminal (zsh)")
  }

  @Test
  func `orphaned agent processes summarize counts per provider in order`() throws {
    let processes = OrphanedAgentProcesses([
      try #require(OrphanedAgentProcess.stub(parentPID: 1, executablePath: "/Users/me/.codex/bin/codex")),
      try #require(OrphanedAgentProcess.stub(parentPID: 1, executablePath: "/Users/me/.local/share/claude/versions/2.1.284")),
      try #require(OrphanedAgentProcess.stub(parentPID: 1, executablePath: "/Users/me/.codex/bin/codex")),
    ])

    #expect(processes?.summary == "2 codex, 1 claude")
  }
}
