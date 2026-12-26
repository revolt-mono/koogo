import Darwin

struct CPUTicks: Sendable {
  let user: UInt32
  let system: UInt32
  let idle: UInt32

  static func read() throws -> CPUTicks {
    guard let info = MachHost.statistics(HOST_CPU_LOAD_INFO, as: host_cpu_load_info(), from: host_statistics) else {
      throw ActivityReadFailure.cpu
    }
    let ticks = info.cpu_ticks
    return CPUTicks(user: ticks.0 &+ ticks.3, system: ticks.1, idle: ticks.2)
  }
}

struct CPULoad: Sendable {
  init(from previous: CPUTicks, to next: CPUTicks) {
    let user = Double(next.user &- previous.user)
    let system = Double(next.system &- previous.system)
    let idle = Double(next.idle &- previous.idle)
    let elapsed = max(user + system + idle, 1)
    self.user = user / elapsed
    self.system = system / elapsed
  }

  let user: Double
  let system: Double

  var total: Double {
    user + system
  }

  static func physicalCores() throws -> Int {
    var count: Int32 = 0
    var size = MemoryLayout<Int32>.size
    guard sysctlbyname("hw.physicalcpu", &count, &size, nil, 0) == 0 else { throw ActivityReadFailure.cpu }
    return Int(count)
  }
}
