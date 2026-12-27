import Testing

@testable import QuickActions

struct AppLeftoversTests {
  @Test
  func `everything an exited app started stops when no other app runs there`() {
    let leftovers = leftovers(running: [Self.running("/Applications/Other.app", in: 90)])

    #expect(leftovers.coalitions == [10, 11, 20])
    #expect(leftovers.jobs.map(\.label) == ["server", "never-run"])
    #expect(!leftovers.isSharedWithRunningApp)
  }

  @Test(arguments: [
    running("/Applications/Editor.app", in: 10),
    running("/Applications/Notes.app/Contents/Editor.app", in: 10),
    running("/Applications/Menu.app", as: .menuBar, in: 10),
    running("/Applications/Notes.app.backup/Menu.app", as: .menuBar, in: 10),
  ])
  func `processes sharing a coalition with a running app are spared`(app: AppLeftovers.RunningApp) {
    let leftovers = leftovers(running: [app])

    #expect(leftovers.coalitions == [11, 20])
    #expect(leftovers.jobs.map(\.label) == ["server", "never-run"])
    #expect(leftovers.isSharedWithRunningApp)
  }

  @Test
  func `a menu bar app is independent of an exited app without a bundle`() {
    let leftovers = leftovers(
      of: nil,
      running: [Self.running("/Applications/Menu.app", as: .menuBar, in: 10)],
    )

    #expect(leftovers.coalitions == [11, 20])
    #expect(leftovers.isSharedWithRunningApp)
  }

  @Test
  func `a job whose coalition holds a running app is spared`() {
    let leftovers = leftovers(running: [Self.running("/Applications/Editor.app", in: 20)])

    #expect(leftovers.coalitions == [10, 11])
    #expect(leftovers.jobs.map(\.label) == ["never-run"])
    #expect(leftovers.isSharedWithRunningApp)
  }

  @Test(arguments: [
    running("/Applications/Notes.app/Contents/Helper.app", as: .menuBar, in: 10),
    running("/Applications/Tool.app/Contents/XPCServices/Agent.xpc", as: .menuBar, in: 10),
    running("/usr/local/bin/server", as: .menuBar, in: 10),
    running(nil, as: .menuBar, in: 10),
    running("/Applications/Daemon.app", as: .background, in: 10),
    running("/Applications/Unknown.app", as: nil, in: 10),
  ])
  func `helpers of an exited app do not keep the app alive`(helper: AppLeftovers.RunningApp) {
    let leftovers = leftovers(running: [helper])

    #expect(leftovers.coalitions == [10, 11, 20])
    #expect(!leftovers.isSharedWithRunningApp)
  }

  private static func running(
    _ bundlePath: String?,
    as kind: LaunchServicesRole.Kind? = .foreground,
    in coalition: UInt64,
  ) -> AppLeftovers.RunningApp {
    AppLeftovers.RunningApp(role: LaunchServicesRole(kind: kind, bundlePath: bundlePath), coalition: coalition)
  }

  private func leftovers(
    of bundlePath: String? = "/Applications/Notes.app",
    running: [AppLeftovers.RunningApp],
  ) -> AppLeftovers {
    AppLeftovers(
      of: LaunchServicesRole(kind: .foreground, bundlePath: bundlePath),
      coalitions: [10, 11],
      jobs: [
        LaunchdJob(label: "server", description: "jetsam coalition = {\n\t\tID = 20\n"),
        LaunchdJob(label: "never-run", description: "state = not running\n"),
      ],
      running: running,
    )
  }
}
