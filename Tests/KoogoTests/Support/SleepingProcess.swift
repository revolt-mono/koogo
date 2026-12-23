import Foundation

final class SleepingProcess {
  init() throws {
    let process = Process()
    process.executableURL = URL(filePath: "/bin/sleep")
    process.arguments = ["30"]
    try process.run()
    self.process = process
  }

  deinit {
    process.terminate()
  }

  var pid: pid_t {
    process.processIdentifier
  }

  func endingSignal() -> Int32 {
    process.terminate()
    process.waitUntilExit()
    return process.terminationStatus
  }

  private let process: Process
}
