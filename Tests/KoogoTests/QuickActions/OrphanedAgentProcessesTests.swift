import Foundation
import KoogoCore
import ProcessKit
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

  @Test
  func `force terminating orphaned agents kills every one`() throws {
    let processes = [try SleepingProcess(), try SleepingProcess()]
    let orphans = try processes.map { process in
      let identity = try #require(LibProc.identity(of: process.pid))
      let scanned = ScannedProcess(parentPID: 1, hasTerminal: false, executablePath: claudePath)
      return try #require(OrphanedAgentProcess(identity, in: [process.pid: scanned]))
    }

    try #require(OrphanedAgentProcesses(orphans)).forceTerminate()

    #expect(processes.map { $0.endingSignal() } == [SIGKILL, SIGKILL])
  }

  /// macos checks every new executable at first launch, which can stall ci.
  @Test(.desktopOnly)
  func `a scan finds an agent left below launchd but not one in a terminal and stops only the former`() async throws {
    let codex = try scratch.makeTemporaryDirectory().appending(path: "codex")
    try FileManager.default.copyItem(at: URL(filePath: "/bin/sleep"), to: codex)
    // macos kills a copied system executable that keeps its apple signature.
    let codesign = try Process.run(URL(filePath: "/usr/bin/codesign"), arguments: ["-f", "-s", "-", codex.path])
    codesign.waitUntilExit()
    try #require(codesign.terminationStatus == 0)
    let orphan = try await LaunchdChild(sleep: codex)
    let inTerminal = try await LaunchdChild(sleep: codex, inTerminal: true)

    // limited to these two, so the test never stops the agents of the person running the suite.
    let found = try await OrphanedAgentProcesses.running()?.values.filter {
      [orphan.pid, inTerminal.pid].contains($0.identity.pid)
    } ?? []
    #expect(found.map(\.identity.pid) == [orphan.pid])
    #expect(found.map(\.provider) == [.codex])

    try OrphanedAgentProcesses(found)?.forceTerminate()

    try await Poll.until { !orphan.isRunning }
    #expect(inTerminal.isRunning)
  }

  private let scratch = Scratch()
  private let claudePath = "/Users/me/.local/share/claude/versions/2.1.284"

  private func daemon(parentPID: pid_t = 1) -> ScannedProcess {
    ScannedProcess(parentPID: parentPID, hasTerminal: false, executablePath: "/usr/local/bin/daemon")
  }

  private func provider(below ancestors: [pid_t: ScannedProcess]) -> Provider? {
    OrphanedAgentProcess.stub(parentPID: 900, executablePath: claudePath, ancestors: ancestors)?.provider
  }
}
