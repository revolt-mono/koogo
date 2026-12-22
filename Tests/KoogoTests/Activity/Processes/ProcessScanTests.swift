import Foundation
import Testing

@testable import Activity

struct ProcessScanTests {
  @Test
  func `the running machine measures this process`() async {
    await #expect(processExitsWith: .success) {
      let before = try ProcessScan.read()
      // parallel tests contend for cores, so spin on this process's own cpu clock rather than the wall clock.
      let spinUntil = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) + 300_000_000
      while clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) < spinUntil { }
      let after = try ProcessScan.read()

      let earlier = try #require(before.records.first { $0.pid == getpid() })
      let later = try #require(after.records.first { $0.pid == getpid() })
      #expect(later.footprint > 0)
      #expect(later.responsiblePID > 0)
      #expect(later.parentPID == getppid())
      #expect(later.executablePath.hasPrefix("/"))
      let busy = later.cpuTime - earlier.cpuTime
      #expect(busy >= .milliseconds(250))
      #expect(busy < after.taken - before.taken + .milliseconds(100))
      #expect(after.records.contains { $0.gpuTime > .zero })
    }
  }

  @Test
  func `the running machine stamps a process with its launch`() async throws {
    let beforeLaunch = SuspendingClock.now
    let process = try SleepingProcess()
    let afterLaunch = SuspendingClock.now

    var scanned: SuspendingClock.Instant?
    try await Poll.until {
      scanned = (try? ProcessScan.read())?.records.first { $0.pid == process.pid }?.launched
      return scanned != nil
    }

    let launched = try #require(scanned)
    #expect(launched >= beforeLaunch)
    #expect(launched <= afterLaunch)
  }
}
