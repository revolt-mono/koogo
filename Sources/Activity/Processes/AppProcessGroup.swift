import Foundation
import KoogoCore
import os
import ProcessKit

struct AppProcessMember: Sendable {
  let identity: ProcessIdentity
  let name: String
  let depth: Int
  let footprint: UInt64
  let cpu: Double
  let gpu: Double
}

struct AppProcessGroup: Identifiable, Sendable {
  let id: pid_t
  let name: String
  let iconPath: String
  let members: [AppProcessMember]

  var footprint: UInt64 {
    members.reduce(0) { $0 + $1.footprint }
  }

  var cpu: Double {
    members.reduce(0) { $0 + $1.cpu }
  }

  var gpu: Double {
    members.reduce(0) { $0 + $1.gpu }
  }

  static func heaviest(
    in scan: ProcessScan,
    since previous: ProcessScan,
    identity: (ProcessRecord) -> AppIdentity?,
  ) -> [AppProcessGroup] {
    let interval = ScanInterval(from: previous, to: scan)
    return Dictionary(grouping: scan.records, by: \.responsiblePID)
      .map { responsiblePID, members in
        (id: responsiblePID, members: members, footprint: members.reduce(0) { $0 + $1.footprint })
      }
      .sorted { ($0.footprint, $1.id) > ($1.footprint, $0.id) }
      .prefix(20)
      .map { group in
        let leader =
          group.members.first { $0.pid == group.id } ?? group.members.min { $0.launched < $1.launched }!
        let app = identity(leader) ?? AppIdentity(executablePath: leader.executablePath)
        return AppProcessGroup(
          id: group.id,
          name: app.name,
          iconPath: app.iconPath,
          members: nested(group.members, under: leader, interval: interval),
        )
      }
  }

  func forceTerminate() {
    for member in members {
      do {
        try LibProc.forceKill(member.identity)
      } catch {
        Logger.activity.error("force terminate failed pid=\(member.identity.pid): \(error, privacy: .public)")
      }
    }
  }

  private static func nested(
    _ records: [ProcessRecord],
    under leader: ProcessRecord,
    interval: ScanInterval,
  ) -> [AppProcessMember] {
    let ordered = records.sorted { ($0.footprint, $1.pid) > ($1.footprint, $0.pid) }
    let children = Dictionary(grouping: ordered, by: \.parentPID)
    let pids = Set(ordered.map(\.pid))
    var members = [AppProcessMember]()
    members.reserveCapacity(ordered.count)

    func append(_ record: ProcessRecord, depth: Int) {
      members.append(
        AppProcessMember(
          identity: record.identity,
          name: memberName(of: record, under: leader),
          depth: depth,
          footprint: record.footprint,
          cpu: interval.load(of: record, \.cpuTime),
          gpu: interval.load(of: record, \.gpuTime),
        )
      )
      for child in children[record.pid] ?? [] {
        append(child, depth: depth + 1)
      }
    }

    for root in ordered where !pids.contains(root.parentPID) {
      append(root, depth: 0)
    }
    return members
  }

  private static func memberName(of record: ProcessRecord, under leader: ProcessRecord) -> String {
    let name = record.executableName
    let helper = "\(leader.executableName) Helper"
    if name == helper {
      return "Helper"
    }
    guard name.hasPrefix("\(helper) ("), name.hasSuffix(")") else { return name }
    return String(name.dropFirst(helper.count + 2).dropLast())
  }
}

private struct ScanInterval {
  init(from previous: ProcessScan, to scan: ProcessScan) {
    start = previous.taken
    elapsed = scan.taken - previous.taken
    earlier = previous.recordsByPID
  }

  func load(of record: ProcessRecord, _ time: KeyPath<ProcessRecord, Duration>) -> Double {
    let before = record.launched >= start ? .zero : earlier[record.pid]?[keyPath: time]
    guard let before, record[keyPath: time] >= before else { return 0 }
    return (record[keyPath: time] - before) / elapsed
  }

  private let start: SuspendingClock.Instant
  private let elapsed: Duration
  private let earlier: [pid_t: ProcessRecord]
}
