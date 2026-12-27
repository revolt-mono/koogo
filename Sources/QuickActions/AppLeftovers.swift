struct AppLeftovers {
  init(of app: LaunchServicesRole, coalitions: Set<UInt64>, jobs: [LaunchdJob], running: [RunningApp]) {
    let inUse = Set(running.filter { !app.owns($0.role) }.compactMap(\.coalition))
    let started = coalitions.union(jobs.compactMap(\.coalition))
    self.coalitions = started.subtracting(inUse)
    self.jobs = jobs.filter { job in job.coalition.map { !inUse.contains($0) } ?? true }
    isSharedWithRunningApp = !started.isDisjoint(with: inUse)
  }

  struct RunningApp {
    let role: LaunchServicesRole
    let coalition: UInt64?
  }

  let coalitions: Set<UInt64>
  let jobs: [LaunchdJob]
  let isSharedWithRunningApp: Bool
}
