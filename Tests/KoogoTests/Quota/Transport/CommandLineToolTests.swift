import Foundation
import Testing

@testable import Koogo

struct CommandLineToolTests {
  @Test
  func `only a successful lookup with a known country can authorize a provider`() throws {
    let url = try #require(URL(string: "https://geo.example/"))
    func denial(_ body: String, status: Int = 200) throws -> ProviderUpstreamAccess.Denial? {
      let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
      return ProviderUpstreamAccess.denial(for: (Data(body.utf8), response))
    }

    #expect(ProviderUpstreamAccess.denial(for: nil) == .unknownRegion)
    #expect(try denial(#"{"country":"China","country_code":"CN"}"#) == .restrictedRegion)
    for (status, body) in [
      (429, #"{"country_code":"SG"}"#),
      (200, "<html>Sign in</html>"),
      (200, #"{"country_code":null}"#),
      (200, #"{"country":"SG"}"#),
    ] + ["XX", "T1", "001", "EU", "cn", " SG"].map({ (200, #"{"country_code":"\#($0)"}"#) }) {
      #expect(try denial(body, status: status) == .unknownRegion)
    }
    for country in ["SG", "HK", "MO", "TW"] {
      #expect(try denial(#"{"country_code":"\#(country)"}"#) == nil)
    }
  }

  @Test
  func `tools run in an empty directory with a fixed environment instead of the apps own`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let executable = try TestExecutable.make(
      in: root,
      script: """
        #!/bin/sh
        printf '%s|%s|%s|%s' "$CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC" "$USER" "$PATH" "$(pwd -P)"
        """,
    )
    setenv("CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC", "1", 1)
    defer { unsetenv("CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC") }

    let output = try await CommandLineTool(candidates: [executable], timeout: .seconds(3))
      .session([]) { streams in
        var streams = streams
        return try await streams.first { $0 }
      }
    let fields = try #require(String(bytes: output, encoding: .utf8)).split(
      separator: "|",
      omittingEmptySubsequences: false,
    )

    #expect(fields.count == 4)
    #expect(fields[0] == "")
    #expect(String(fields[1]) == NSUserName())
    #expect(fields[2].hasPrefix("\(root.path):"))
    #expect(fields[2].contains(":/opt/homebrew/bin:"))
    try #expect(FileManager.default.contentsOfDirectory(atPath: String(fields[3])) == [])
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
