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
        #!/bin/sh
        printf '%s|%s|%s|%s\\n' "$(/usr/bin/env | /usr/bin/cut -d= -f1 | /usr/bin/xargs)" "$USER" "$PATH" "$(pwd -P)"
        """,
    )

    let output = try await CommandLineTool(candidates: [executable], timeout: .seconds(3))
      .session([]) { streams in
        var streams = streams
        return try await streams.first { $0 }
      }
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
  func `reply near the deadline survives a slow exit`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let executable = try TestExecutable.make(
      in: root,
      script: """
        #!/bin/sh
        trap '' TERM
        sleep 0.2
        printf 'reply\\n'
        while :; do :; done
        """,
    )

    let reply = try await CommandLineTool(candidates: [executable], timeout: .seconds(1))
      .session([]) { streams in
        var streams = streams
        return try await streams.first { $0 }
      }

    #expect(reply == Data("reply".utf8))
  }

  private let scratch = Scratch()
}
