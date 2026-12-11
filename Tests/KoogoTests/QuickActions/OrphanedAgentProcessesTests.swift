import Foundation
import Testing

@testable import QuickActions

struct OrphanedAgentProcessesTests {
  @Test
  func `orphaned agent process recognizes agent executables without a terminal`() {
    let orphans = [
      claudePath,
      "/Users/me/.codex/packages/standalone/releases/0.158.0-aarch64-apple-darwin/bin/codex",
    ].map { OrphanedAgentProcess.stub(parentPID: 1, executablePath: $0)?.provider }

    #expect(orphans == [.claude, .codex])
    #expect(OrphanedAgentProcess.stub(parentPID: 900, executablePath: claudePath) != nil, "daemon children count without launchd")
    #expect(OrphanedAgentProcess.stub(parentPID: 1, executablePath: "/opt/tool/versions/2.1.284") == nil)
    #expect(OrphanedAgentProcess.stub(parentPID: 1, executablePath: "/Users/me/.local/share/claude/node") == nil)
  }

  @Test
  func `orphaned agent process skips terminal sessions and own quota reads`() {
    #expect(OrphanedAgentProcess.stub(parentPID: 1, hasTerminal: true, executablePath: claudePath) == nil)
    #expect(OrphanedAgentProcess.stub(parentPID: ProcessInfo.processInfo.processIdentifier, executablePath: claudePath) == nil)
  }

  private let claudePath = "/Users/me/.local/share/claude/versions/2.1.284"
}
