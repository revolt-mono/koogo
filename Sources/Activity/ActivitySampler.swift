enum ActivityReadFailure: Error {
  case cpu
  case memory
  case processes
}

struct ActivitySample: Sendable {
  let taken: SuspendingClock.Instant
  let cpu: CPULoad
  let cores: Int
  let memory: MemoryUsage
  let gpu: GPULoad?
  let battery: BatteryState?
  let processes: [AppProcessGroup]
}

actor ActivitySampler {
  func sample() async throws -> ActivitySample {
    let previous = try await baseline()
    let current = try Counters.read()
    counters = current
    let processes = AppProcessGroup.heaviest(in: current.processes, since: previous.processes) {
      AppIdentity.running($0.pid)
    }
    return ActivitySample(
      taken: current.processes.taken,
      cpu: CPULoad(from: previous.ticks, to: current.ticks),
      cores: try CPULoad.physicalCores(),
      memory: try MemoryUsage.read(),
      gpu: GPULoad.read(),
      battery: BatteryState.read(),
      processes: processes,
    )
  }

  private struct Counters {
    let ticks: CPUTicks
    let processes: ProcessScan

    static func read() throws -> Counters {
      Counters(ticks: try CPUTicks.read(), processes: try ProcessScan.read())
    }
  }

  private static let countersExpireAfter = Duration.seconds(10)

  private var counters: Counters?

  private func baseline() async throws -> Counters {
    if let counters, SuspendingClock.now - counters.processes.taken < Self.countersExpireAfter {
      return counters
    }
    let fresh = try Counters.read()
    try await Task.sleep(for: .milliseconds(250))
    return fresh
  }
}
