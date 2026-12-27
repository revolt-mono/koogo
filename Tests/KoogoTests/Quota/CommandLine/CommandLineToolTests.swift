import Foundation
import Testing

@testable import Quota

struct CommandLineToolTests {
  @Test
  func `tools run in an empty directory with a fixed environment instead of the apps own`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let executable = try TestExecutable.make(
      in: root,
      script: """
        printf '%s|%s|%s|%s\\n' "$(/usr/bin/env | /usr/bin/cut -d= -f1 | /usr/bin/xargs)" "$USER" "$PATH" "$(pwd -P)"
        """,
    )

    let output = try await CommandLineTool(candidates: [executable], timeout: .seconds(3)).firstLine()
    let fields = try #require(String(bytes: output, encoding: .utf8)).components(separatedBy: "|")

    try #require(fields.count == 4)
    let setByShell: Set = ["PWD", "SHLVL", "_"]
    #expect(Set(fields[0].components(separatedBy: " ")).subtracting(setByShell) == ["HOME", "PATH", "USER"])
    #expect(fields[1] == NSUserName())
    #expect(fields[2].hasPrefix("\(root.path):"))
    #expect(fields[2].contains(":/opt/homebrew/bin:"))
    try #expect(FileManager.default.contentsOfDirectory(atPath: fields[3]) == [])
  }

  @Test
  func `only an executable candidate runs`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let notExecutable = root.appending(path: "tool")
    try Data().write(to: notExecutable)
    let unusable = [root.appending(path: "missing"), notExecutable]
    let executable = try TestExecutable.make(in: root, script: "printf 'reply\\n'")

    #expect(try await CommandLineTool(candidates: unusable + [executable]).firstLine() == Data("reply".utf8))
    await #expect(throws: ToolFailure.notFound) { try await CommandLineTool(candidates: unusable).firstLine() }
  }

  @Test
  func `a reply survives an exit slower than the deadline`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let executable = try TestExecutable.make(
      in: root,
      script: """
        trap '' TERM
        printf 'reply\\n'
        while IFS= read -r _; do :; done
        """,
    )

    let reply = try await CommandLineTool(candidates: [executable], timeout: .seconds(1)).firstLine()

    #expect(reply == Data("reply".utf8))
  }

  @Test(arguments: [
    (isCancelled: false, failure: ToolFailure.timedOut),
    (isCancelled: true, failure: .closed),
  ])
  func `a timed out or cancelled session kills the tool and its children`(
    isCancelled: Bool,
    failure: ToolFailure,
  ) async throws {
    let root = try scratch.makeTemporaryDirectory()
    let toolMarker = root.appending(path: "tool")
    let childMarker = root.appending(path: "child")
    let executable = try TestExecutable.make(
      in: root,
      script: """
        trap '' TERM
        printf '%s' "$$" > '\(toolMarker.path)'
        /bin/sleep 30 &
        printf '%s' "$!" > '\(childMarker.path)'
        wait
        """,
    )
    let tool = CommandLineTool(candidates: [executable], timeout: isCancelled ? .seconds(30) : .seconds(2))
    let session = Task { try await tool.firstLine() }
    try await Poll.until { FileManager.default.fileExists(atPath: childMarker.path) }
    if isCancelled {
      session.cancel()
    }

    await #expect(throws: failure) { try await session.value }
    for marker in [toolMarker, childMarker] {
      try await Poll.untilExit(pidIn: marker)
    }
  }

  @Test
  func `a child started while the tool shuts down is killed too`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let readyMarker = root.appending(path: "ready")
    let childMarker = root.appending(path: "child")
    let executable = try TestExecutable.make(
      in: root,
      script: """
        terminate() {
          (trap '' TERM; exec /bin/sleep 30) &
          printf '%s' "$!" > '\(childMarker.path)'
          exit 0
        }
        trap terminate TERM
        : > '\(readyMarker.path)'
        while IFS= read -r _; do :; done
        """,
    )
    let tool = CommandLineTool(candidates: [executable], timeout: .seconds(30))
    let session = Task { try await tool.firstLine() }
    try await Poll.until { FileManager.default.fileExists(atPath: readyMarker.path) }
    session.cancel()

    await #expect(throws: ToolFailure.closed) { try await session.value }
    try await Poll.untilExit(pidIn: childMarker)
  }

  private let scratch = Scratch()
}

extension CommandLineTool {
  fileprivate func firstLine() async throws -> Data {
    try await session([]) { streams in
      var streams = streams
      return try await streams.first { $0 }
    }
  }
}
