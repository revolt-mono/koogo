import Darwin
import Foundation
import Security
import Testing

@testable import QuickActions

struct LingeringAppsTests {
  @Test(.enabled(if: hasGraphicalSession, "Launches an app, which needs a logged-in graphical session."))
  func `an exited app lingers until its processes and launchd jobs are stopped`() async throws {
    let app = try ExitedApp()
    try await Poll.until { app.startedPIDs.count == 3 }
    var found: LingeringApps?
    try await Poll.until {
      found = try await app.lingering()
      return found != nil
    }
    let lingering = try #require(found)
    #expect(lingering.values.map(\.remnantNames) == [["sleep", app.name]])

    try await lingering.forceTerminate()

    try await Poll.until { app.startedPIDs.allSatisfy { kill($0, 0) != 0 } }
    #expect(try await app.lingering() == nil)
  }

  private static var hasGraphicalSession: Bool {
    var attributes = SessionAttributeBits()
    return SessionGetInfo(callerSecuritySession, nil, &attributes) == errSessionSuccess
      && attributes.contains(.sessionHasGraphicAccess)
  }
}

private final class ExitedApp {
  init() throws {
    directory = try scratch.makeTemporaryDirectory()
    let executable = bundle.appending(path: "Contents/MacOS/app")
    let job = directory.appending(path: "job.plist")
    try FileManager.default.createDirectory(
      at: executable.deletingLastPathComponent(),
      withIntermediateDirectories: true,
    )
    try write(
      [
        "CFBundleExecutable": "app",
        "CFBundleIdentifier": name,
        "CFBundleName": name,
        "CFBundlePackageType": "APPL",
        "LSUIElement": true,
      ],
      to: bundle.appending(path: "Contents/Info.plist"),
    )
    try write(
      [
        "AbandonProcessGroup": true,
        "KeepAlive": true,
        "Label": name,
        "ProgramArguments": ["/bin/sh", "-c", "sleep 60 & echo $! $$ >> '\(pids.path)'; exec sleep 60"],
      ],
      to: job,
    )
    let script = """
      #!/bin/sh
      sleep 60 &
      echo $! >> '\(pids.path)'
      launchctl bootstrap gui/$(id -u) '\(job.path)'
      """
    try script.write(to: executable, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
    try run("/usr/bin/open", "-g", bundle.path)
  }

  deinit {
    try? run("/bin/launchctl", "bootout", "gui/\(getuid())/\(name)")
    for pid in startedPIDs {
      kill(pid, SIGKILL)
    }
  }

  let name = "koogo-test-\(UUID().uuidString)"

  var startedPIDs: [pid_t] {
    let contents = (try? String(contentsOf: pids, encoding: .utf8)) ?? ""
    return contents.split(whereSeparator: \.isWhitespace).compactMap { pid_t($0) }
  }

  /// limited to this app, so the test never stops the apps of the person running the suite.
  func lingering() async throws -> LingeringApps? {
    LingeringApps(try await LingeringApps.running()?.values.filter { $0.name == name } ?? [])
  }

  private let scratch = Scratch()
  private let directory: URL

  private var bundle: URL {
    directory.appending(path: "\(name).app")
  }

  private var pids: URL {
    directory.appending(path: "pids")
  }

  private func write(_ propertyList: [String: Any], to file: URL) throws {
    try PropertyListSerialization.data(fromPropertyList: propertyList, format: .xml, options: 0).write(to: file)
  }

  private func run(_ executable: String, _ arguments: String...) throws {
    let process = Process()
    process.executableURL = URL(filePath: executable)
    process.arguments = arguments
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
  }
}
