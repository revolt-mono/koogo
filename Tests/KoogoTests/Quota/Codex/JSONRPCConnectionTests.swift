import Foundation
import Testing

@testable import Quota

struct JSONRPCConnectionTests {
  @Test
  func `requests own their ids and notifications have no id`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let transcript = root.appending(path: "requests")
    let executable = try TestExecutable.make(
      in: root,
      script: """
        IFS= read -r request
        printf '%s\\n' "$request" > '\(transcript.path)'
        printf '%s\\n' '{"id":1,"result":{"value":10}}'
        IFS= read -r request
        printf '%s\\n' "$request" >> '\(transcript.path)'
        IFS= read -r request
        printf '%s\\n' "$request" >> '\(transcript.path)'
        printf '%s\\n' '{"method":"progress","params":{}}'
        printf '%s\\n' '{"id":1,"result":"old response"}'
        printf '%s' '{"id":2,"result":{"value":20}}'
        """,
    )

    let tool = CommandLineTool(candidates: [executable], timeout: .seconds(3))
    let values = try await tool.session([]) { streams in
      var connection = JSONRPCConnection(streams)
      let first: ValueResponse = try await connection.request("first", params: Never?.none)
      try await connection.notify("ready")
      let second: ValueResponse = try await connection.request("second", params: Never?.none)
      return [first.value, second.value]
    }

    #expect(values == [10, 20])
    let requests = try JSONSerialization.jsonObjects(inLinesOf: transcript)
    #expect(requests.map { $0["method"] as? String } == ["first", "ready", "second"])
    #expect(requests.map { $0["id"] as? Int } == [1, nil, 2])
    #expect(requests.first?["params"] == nil)
  }

  @Test
  func `malformed messages cannot become success`() async throws {
    let root = try scratch.makeTemporaryDirectory()
    let replies = [
      #"{"id":1}"#,
      #"{"id":1,"result":null}"#,
      #"{"id":1,"error":null}"#,
      "invalid json",
    ]
    for reply in replies {
      let executable = try TestExecutable.make(
        in: root,
        script: """
          IFS= read -r request
          printf '%s\\n' '\(reply)'
          """,
      )
      let tool = CommandLineTool(candidates: [executable], timeout: .seconds(3))
      await #expect(throws: ToolFailure.invalidMessage, "\(reply)") {
        try await tool.session([]) { streams in
          var connection = JSONRPCConnection(streams)
          let _: ValueResponse = try await connection.request("read", params: Never?.none)
        }
      }
    }
  }

  private let scratch = Scratch()
}

private struct ValueResponse: Decodable {
  let value: Int
}
