import Darwin
import Foundation
import ProcessKit
import Testing

final class LaunchdChild {
  init(sleep: URL = URL(filePath: "/bin/sleep"), inTerminal: Bool = false) async throws {
    let marker = try scratch.makeTemporaryDirectory().appending(path: "pid")
    let launcher = Process()
    launcher.executableURL = URL(filePath: "/usr/bin/perl")
    launcher.arguments =
      ["-MPOSIX=setsid", "-e", "fork and exit; setsid; exec @ARGV"]
        + (inTerminal ? ["/usr/bin/script", "-q", "/dev/null"] : [])
        + ["/bin/sh", "-c", #"echo $$ > "$0"; exec "$1" 30"#, marker.path, sleep.path]
    launcher.standardInput = FileHandle.nullDevice
    launcher.standardOutput = FileHandle.nullDevice
    try launcher.run()
    launcher.waitUntilExit()

    var started: ProcessIdentity?
    try await Poll.until {
      started = (try? String(contentsOf: marker, encoding: .utf8))
        .flatMap { pid_t($0.trimmingCharacters(in: .newlines)) }
        .flatMap(LibProc.identity)
      return started != nil
    }
    identity = try #require(started)
    let pid = identity.pid
    try await Poll.until {
      LibProc.executablePath(of: pid).map { URL(filePath: $0).lastPathComponent } == sleep.lastPathComponent
    }
  }

  deinit {
    try? LibProc.forceKill(identity)
  }

  var pid: pid_t {
    identity.pid
  }

  var isRunning: Bool {
    LibProc.identity(of: pid) == identity
  }

  private let identity: ProcessIdentity
  private let scratch = Scratch()
}
