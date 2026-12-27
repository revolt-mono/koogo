import Darwin
import ProcessKit
import Testing

struct LibProcTests {
  @Test
  func `only a process with a controlling terminal reports one`() async throws {
    let detached = try await LaunchdChild()
    let inTerminal = try await LaunchdChild(inTerminal: true)

    let detachedInfo = try #require(LibProc.bsdInfo(of: detached.pid))
    #expect(detachedInfo.parentPID == 1)
    #expect(!detachedInfo.hasTerminal)
    #expect(try #require(LibProc.bsdInfo(of: inTerminal.pid)).hasTerminal)
  }

  @Test
  func `a coalition lists this process and its children`() throws {
    let child = try SleepingProcess()
    let coalition = try #require(LibProc.coalition(of: getpid()))

    #expect(LibProc.coalition(of: child.pid) == coalition)
    let pids = try #require(LibProc.pids(inCoalitions: [coalition]))
    #expect(Set(pids).isSuperset(of: [getpid(), child.pid]))
    #expect(LibProc.pids(inCoalitions: []) == [])
  }
}
