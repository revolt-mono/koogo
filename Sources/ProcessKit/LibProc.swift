import Darwin
import System

package struct ProcessIdentity: Hashable, Sendable {
  package let pid: pid_t

  let startTicks: UInt64
}

extension ProcessIdentity {
  package init(pid: pid_t, usage: rusage_info_v4) {
    self.init(pid: pid, startTicks: usage.ri_proc_start_abstime)
  }
}

package enum LibProc {
  package struct BSDInfo {
    package let parentPID: pid_t
    package let hasTerminal: Bool
  }

  package static func forceKill(_ process: ProcessIdentity) throws(Errno) {
    guard identity(of: process.pid) == process else { return }
    try forceKill(process.pid)
  }

  package static func forceKill(_ pid: pid_t) throws(Errno) {
    guard Darwin.kill(pid, SIGKILL) == 0 || errno == ESRCH else { throw Errno(rawValue: errno) }
  }

  package static func identity(of pid: pid_t) -> ProcessIdentity? {
    resourceUsage(of: pid).map { ProcessIdentity(pid: pid, usage: $0) }
  }

  package static func currentUserPIDs() -> [pid_t]? {
    pids(PROC_UID_ONLY, matching: getuid())
  }

  package static func pids(inCoalitions coalitions: Set<UInt64>) -> [pid_t]? {
    pids(PROC_ALL_PIDS)?.filter { pid in
      coalition(of: pid).map(coalitions.contains) ?? false
    }
  }

  package static func executablePath(of pid: pid_t) -> String? {
    withUnsafeTemporaryAllocation(of: UInt8.self, capacity: Int(MAXPATHLEN)) { path in
      let pathLength = Int(proc_pidpath(pid, path.baseAddress, UInt32(path.count)))
      return pathLength > 0 ? String(validating: path[..<pathLength], as: UTF8.self) : nil
    }
  }

  package static func bsdInfo(of pid: pid_t) -> BSDInfo? {
    var info = proc_bsdinfo()
    let size = Int32(MemoryLayout<proc_bsdinfo>.size)
    guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
      return nil
    }
    // the kernel reports `NODEV` for a process without a controlling terminal.
    return BSDInfo(parentPID: pid_t(info.pbi_ppid), hasTerminal: info.e_tdev != UInt32.max)
  }

  /// launch services and launchd identify a coalition by its jetsam id.
  package static func coalition(of pid: pid_t) -> UInt64? {
    // `struct proc_pidcoalitioninfo` and its flavor are missing from the public sdk.
    var info = (resource: UInt64(0), jetsam: UInt64(0), reserved: (UInt64(0), UInt64(0), UInt64(0)))
    let size = Int32(MemoryLayout.size(ofValue: info))
    guard proc_pidinfo(pid, 20, 0, &info, size) == size else {
      return nil
    }
    return info.jetsam
  }

  package static func resourceUsage(of pid: pid_t) -> rusage_info_v4? {
    var usage = rusage_info_v4()
    let status = withUnsafeMutablePointer(to: &usage) { pointer in
      pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
        proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
      }
    }
    return status == 0 ? usage : nil
  }

  private static func pids(_ type: Int32, matching value: UInt32 = 0) -> [pid_t]? {
    let type = UInt32(type)
    let pidStride = Int32(MemoryLayout<pid_t>.stride)
    let listedBytes = proc_listpids(type, value, nil, 0)
    guard listedBytes > 0 else { return nil }
    var pids = [pid_t](repeating: 0, count: Int(listedBytes / pidStride) + 256)
    let filledBytes = proc_listpids(type, value, &pids, Int32(pids.count) * pidStride)
    guard filledBytes > 0 else { return nil }
    pids.removeSubrange(Int(filledBytes / pidStride)...)
    return pids
  }
}
