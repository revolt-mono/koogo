import Foundation
import KoogoCore
import Testing

@testable import Usage

struct LogStoreMemoryTests {
  @Test
  func `tracked events retain compact records`() async {
    await #expect(processExitsWith: .success) {
      let workspace = try UsageTestWorkspace()
      let fileCount = 300
      // just past a doubling, where an array that grew by appending holds the most unused room.
      let repliesPerFile = 172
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
      let windowStart = UsageFixture.timestamp.addingTimeInterval(-86_400)
      // the first read in a process also pays for decoders, worker threads, and allocator caches, which stay allocated.
      do {
        var firstRead = LogStore()
        _ = firstRead.refresh(roots: roots, since: windowStart)
      }

      let before = MemoryMeasurement.allocatedHeapBytes()
      var store = LogStore()
      let stats = store.refresh(roots: roots, since: windowStart).stats
      let retainedPerEvent = (MemoryMeasurement.allocatedHeapBytes() - before) / (fileCount * repliesPerFile)

      #expect(stats.events[.claude] == fileCount * repliesPerFile)
      #expect(retainedPerEvent < 105)
    }
  }
}
