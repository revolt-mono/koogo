import Foundation
import Testing

@testable import Koogo

extension MemoryMeasurement {
  struct LogStoreMemoryTests {
    init() throws {
      workspace = try UsageTestWorkspace()
    }

    @Test
    func `tracked events retain compact records`() throws {
      let fileCount = 400
      let repliesPerFile = 125
      for file in 0..<fileCount {
        let replies = (0..<repliesPerFile).map { reply in
          let serial = String(format: "%08d%04d", file, reply)
          return """
            {"type":"assistant","timestamp":"2026-08-25T12:00:00.000Z","requestId":"req_011CVbXq7\(serial)","effort":"high","message":{"id":"msg_01Hx9QmV3\(serial)","model":"claude-mythos-5-1","usage":{"input_tokens":10,"output_tokens":20}}}
            """
        }
        try workspace.write(
          replies.joined(separator: "\n") + "\n",
          to: workspace.claudeProjects.appending(path: "project/session-\(file).jsonl"),
        )
      }
      let roots = Provider.claude.logRoots(under: workspace.root)

      let before = MemoryMeasurement.allocatedHeapBytes()
      var store = LogStore()
      let stats = store.refresh(roots: roots, since: UsageFixture.timestamp.addingTimeInterval(-86_400)) { _ in }
      let retainedPerEvent = (MemoryMeasurement.allocatedHeapBytes() - before) / (fileCount * repliesPerFile)

      #expect(stats.events[.claude] == fileCount * repliesPerFile)
      #expect(retainedPerEvent < 110)
    }

    private let workspace: UsageTestWorkspace
  }
}
