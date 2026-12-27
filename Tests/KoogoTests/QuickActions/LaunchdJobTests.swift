import Foundation
import Testing

@testable import QuickActions

struct LaunchdJobTests {
  @Test
  func `a job is matched to processes by its jetsam coalition`() {
    let job = LaunchdJob(
      label: "server",
      description: """
        gui/501/server = {
        \tstate = running

        \tresource coalition = {
        \t\tID = 937
        \t\ttype = resource
        \t}

        \tjetsam coalition = {
        \t\tID = 938
        \t\ttype = jetsam
        \t}
        }
        """,
    )

    #expect(job.coalition == 938)
  }

  @Test
  func `a job missing from launchd is reported as not loaded`() async throws {
    #expect(try await LaunchdJob.loaded("koogo-test-\(UUID().uuidString)") == nil)
  }
}
