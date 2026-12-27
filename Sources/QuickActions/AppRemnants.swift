import Darwin
import ProcessKit

struct AppRemnants: Sendable {
  let jobs: [LaunchdJob]
  let pids: [pid_t]

  /// launch services stops listing the coalition of a job once the job is removed.
  let coalitions: Set<UInt64>

  var isEmpty: Bool {
    jobs.isEmpty && pids.isEmpty && !hasHiddenJobs
  }

  static func load(of app: LaunchServicesApp, earlierCoalitions: Set<UInt64> = []) async throws -> AppRemnants {
    var loadedJobs = [LaunchdJob]()
    for label in app.loadedJobLabels {
      if let job = try await LaunchdJob.loaded(label) {
        loadedJobs.append(job)
      }
    }

    let running = try LaunchServicesApp.running().map { other in
      AppLeftovers.RunningApp(role: other.role, coalition: other.pid.flatMap(LibProc.coalition))
    }
    let leftovers = AppLeftovers(
      of: app.role,
      coalitions: app.coalitions.union(earlierCoalitions),
      jobs: loadedJobs,
      running: running + [.koogo],
    )
    let pids = try pids(in: leftovers.coalitions)
    let isKeptByRunningApp = app.openedIndependentMenuBarApp || leftovers.isSharedWithRunningApp
    return AppRemnants(
      jobs: leftovers.jobs,
      pids: pids,
      coalitions: leftovers.coalitions,
      hasHiddenJobs: leftovers.jobs.isEmpty && pids.isEmpty && !isKeptByRunningApp && app.isLingering,
    )
  }

  func forceTerminate() async throws {
    // launchd restarts killed jobs, and removing a job can leave the processes started by the job running.
    for job in jobs {
      try await job.remove()
    }
    // the pid of a process that exited while the jobs were removed can belong to an unrelated process by now.
    for pid in try Self.pids(in: coalitions) {
      try? LibProc.forceKill(pid)
    }
  }

  /// launch services hides the jobs loaded by earlier runs of a relaunched app.
  private let hasHiddenJobs: Bool

  private static func pids(in coalitions: Set<UInt64>) throws -> [pid_t] {
    guard let pids = LibProc.pids(inCoalitions: coalitions) else { throw LingeringApps.Failure.scan }
    return pids
  }
}

extension AppLeftovers.RunningApp {
  /// launch services does not list a run without an app bundle.
  fileprivate static var koogo: Self {
    Self(role: LaunchServicesRole(kind: .foreground, bundlePath: nil), coalition: LibProc.coalition(of: getpid()))
  }
}
