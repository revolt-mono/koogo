import Foundation
import KoogoCore
import Testing

@testable import QuickActions

struct OrphanedAgentProcessesTests {
  @Test
  func `orphaned agent process recognizes agent executables below launchd or daemons`() {
    let orphans = [
      claudePath,
      "/Users/me/.codex/packages/standalone/releases/0.158.0-aarch64-apple-darwin/bin/codex",
      "/Users/me/codex-cli/CodexCLI.app/Contents/MacOS/codex",
    ].map { OrphanedAgentProcess.stub(executablePath: $0)?.provider }

    #expect(orphans == [.claude, .codex, .codex])
    #expect(provider(below: [900: daemon(parentPID: 800), 800: daemon()]) == .claude)
    #expect(OrphanedAgentProcess.stub(executablePath: "/opt/tool/versions/2.1.284") == nil)
    #expect(OrphanedAgentProcess.stub(executablePath: "/Users/me/.local/share/claude/node") == nil)
  }

  @Test
  func `orphaned agent process skips agents owned by an app, a terminal, or koogo`() {
    let app = ScannedProcess(
      parentPID: 1,
      hasTerminal: false,
      executablePath: "/Applications/Editor.app/Contents/MacOS/Editor",
    )
    let shell = ScannedProcess(parentPID: 1, hasTerminal: true, executablePath: "/bin/zsh")
    let koogoPID = ProcessInfo.processInfo.processIdentifier

    #expect(OrphanedAgentProcess.stub(hasTerminal: true, executablePath: claudePath) == nil)
    #expect(provider(below: [900: daemon(parentPID: 800), 800: daemon(parentPID: 700), 700: app]) == nil)
    #expect(provider(below: [900: daemon(parentPID: 800), 800: shell]) == nil)
    #expect(OrphanedAgentProcess.stub(parentPID: koogoPID, executablePath: claudePath, ancestors: [koogoPID: daemon()]) == nil)
    #expect(provider(below: [900: daemon(parentPID: koogoPID), koogoPID: daemon()]) == nil)
  }

  @Test
  func `orphaned agent process skips lineages that never reach launchd`() {
    #expect(provider(below: [:]) == nil)
    #expect(provider(below: [900: daemon(parentPID: 800)]) == nil)
    #expect(provider(below: [900: daemon(parentPID: 800), 800: daemon(parentPID: 900)]) == nil)
  }

  private let claudePath = "/Users/me/.local/share/claude/versions/2.1.284"

  private func daemon(parentPID: pid_t = 1) -> ScannedProcess {
    ScannedProcess(parentPID: parentPID, hasTerminal: false, executablePath: "/usr/local/bin/daemon")
  }

  private func provider(below ancestors: [pid_t: ScannedProcess]) -> Provider? {
    OrphanedAgentProcess.stub(parentPID: 900, executablePath: claudePath, ancestors: ancestors)?.provider
  }
}
