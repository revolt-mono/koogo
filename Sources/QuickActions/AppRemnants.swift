import Darwin
import ProcessKit

struct AppRemnants: Sendable {
  let jobs: [LaunchdJob]
  let pids: [pid_t]

  /// launch services stops listing the coalition of a job once the job is removed.
  let jobCoalitions: Set<UInt64>

  var isEmpty: Bool {
    jobs.isEmpty && pids.isEmpty && !hasHiddenJobs
  }

  static func load(of app: LaunchServicesApp, removedJobCoalitions: Set<UInt64> = []) async throws -> AppRemnants {
    var loadedJobs = [LaunchdJob]()
    for label in app.loadedJobLabels {
      loadedJobs.append(try await LaunchdJob.loaded(label))
    }

    let independentPIDs = try LaunchServicesApp.running().filter { !app.owns($0) }.compactMap(\.pid)
    let inUse = Set((independentPIDs + [getpid()]).compactMap(LibProc.coalition))
    let coalitions = app.coalitions.union(removedJobCoalitions).union(loadedJobs.compactMap(\.coalition))
    guard let pids = LibProc.pids(inCoalitions: coalitions.subtracting(inUse)) else { throw LingeringApps.Failure.scan }

    let jobs = loadedJobs.filter { job in job.coalition.map { !inUse.contains($0) } ?? true }
    let isKeptByRunningApp = app.openedIndependentMenuBarApp || !coalitions.isDisjoint(with: inUse)
    return AppRemnants(
      jobs: jobs,
      pids: pids,
      jobCoalitions: removedJobCoalitions.union(jobs.compactMap(\.coalition)),
      hasHiddenJobs: jobs.isEmpty && pids.isEmpty && !isKeptByRunningApp && app.isLingering,
    )
  }

  func forceTerminate() async throws {
    // launchd restarts killed jobs, and removing a job can leave the processes started by the job running.
    for job in jobs {
      try await job.remove()
    }
    for pid in pids {
      try? LibProc.forceKill(pid)
    }
  }

  /// launch services hides the jobs loaded by earlier runs of a relaunched app.
  private let hasHiddenJobs: Bool
}
