import Darwin
import Foundation
import KoogoCore
import ProcessKit

struct ScannedProcess: Sendable {
  let parentPID: pid_t
  let hasTerminal: Bool
  let executablePath: String
}

struct OrphanedAgentProcess: Sendable {
  init?(_ identity: ProcessIdentity, in processes: [pid_t: ScannedProcess]) {
    guard
      let process = processes[identity.pid],
      !process.hasTerminal,
      case let executable = URL(filePath: process.executablePath),
      let provider = Provider.allCases.first(where: { $0.ownsProcess(executable) }),
      Self.descendsOnlyFromDaemons(process, in: processes)
    else { return nil }
    self.identity = identity
    self.provider = provider
  }

  let provider: Provider

  fileprivate let identity: ProcessIdentity

  private static let launchdPID: pid_t = 1

  private static func descendsOnlyFromDaemons(_ process: ScannedProcess, in processes: [pid_t: ScannedProcess]) -> Bool {
    var visited = Set<pid_t>()
    var pid = process.parentPID
    while pid != launchdPID {
      guard
        visited.insert(pid).inserted,
        pid != ProcessInfo.processInfo.processIdentifier,
        let ancestor = processes[pid],
        !ancestor.hasTerminal,
        AppBundle.path(containing: ancestor.executablePath) == nil
      else { return false }
      pid = ancestor.parentPID
    }
    return true
  }
}

extension Provider {
  fileprivate func ownsProcess(_ executable: URL) -> Bool {
    switch self {
    case .codex:
      executable.lastPathComponent == "codex"

    case .claude:
      executable.lastPathComponent.wholeMatch(of: /\d+\.\d+\.\d+/) != nil
        && executable.pathComponents.contains("claude")

    case .piAgent:
      false
    }
  }
}

struct OrphanedAgentProcesses: Sendable {
  init?(_ processes: [OrphanedAgentProcess]) {
    guard !processes.isEmpty else {
      return nil
    }
    values = processes
  }

  let values: [OrphanedAgentProcess]

  @concurrent
  static func running() async throws -> OrphanedAgentProcesses? {
    guard let pids = LibProc.currentUserPIDs() else { throw Failure.scan }
    let identities = pids.compactMap(LibProc.identity)
    let processes: [pid_t: ScannedProcess] = pids.reduce(into: [:]) { $0[$1] = scannedProcess($1) }
    return OrphanedAgentProcesses(identities.compactMap { OrphanedAgentProcess($0, in: processes) })
  }

  func forceTerminate() throws {
    var survivor: OrphanedAgentProcess?
    for process in values {
      do {
        try LibProc.forceKill(process.identity)
      } catch {
        survivor = survivor ?? process
      }
    }
    if let survivor {
      throw Failure.termination(survivor)
    }
  }

  private enum Failure: LocalizedError {
    case scan
    case termination(OrphanedAgentProcess)

    var errorDescription: String? {
      switch self {
      case .scan:
        "Could not list running processes."
      case .termination(let process):
        "Could not stop \(process.provider.title) process \(process.identity.pid)."
      }
    }
  }

  private static func scannedProcess(_ pid: pid_t) -> ScannedProcess? {
    guard
      let info = LibProc.bsdInfo(of: pid),
      let executablePath = LibProc.executablePath(of: pid)
    else { return nil }
    return ScannedProcess(
      parentPID: info.parentPID,
      hasTerminal: info.hasTerminal,
      executablePath: executablePath,
    )
  }
}
