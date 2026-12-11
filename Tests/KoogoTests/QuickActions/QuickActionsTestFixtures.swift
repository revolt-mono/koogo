import Foundation

@testable import ProcessKit
@testable import QuickActions

extension LingeringApp {
  static func stub(_ name: String, processes: [(pid: pid_t, name: String)]) -> LingeringApp? {
    LingeringApp(
      serialNumber: name as CFString,
      name: name,
      processes: processes.map {
        RemainingProcess(identity: ProcessIdentity(pid: $0.pid, startTicks: 0), name: $0.name)
      },
    )
  }
}

extension OrphanedAgentProcess {
  static func stub(parentPID: pid_t, hasTerminal: Bool = false, executablePath: String) -> OrphanedAgentProcess? {
    OrphanedAgentProcess(
      ProcessIdentity(pid: 42, startTicks: 0),
      parentPID: parentPID,
      hasTerminal: hasTerminal,
      executablePath: executablePath,
    )
  }
}
