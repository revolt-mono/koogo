import KoogoCore
import Observation
import os

@MainActor
@Observable
package final class ActivityModel {
  package convenience init() {
    self.init(sample: ActivitySampler().sample)
  }

  init(interval: Duration = .seconds(3), sample: @escaping @Sendable () async throws -> ActivitySample) {
    self.interval = interval
    self.sample = sample
  }

  static let historyLength = 32

  private(set) var latest: ActivitySample?

  var cpuTrend: [Double] {
    readings.map(\.cpu)
  }

  var gpuTrend: [Double] {
    readings.compactMap(\.gpu)
  }

  func monitor() async {
    while !Task.isCancelled {
      do {
        let next = try await sample()
        latest = next
        readings.append(Reading(cpu: next.cpu.total, gpu: next.gpu?.utilization))
        readings.removeFirst(max(readings.count - Self.historyLength, 0))
      } catch {
        guard !Task.isCancelled else { return }
        Logger.activity.error("sample failed error=\(String(describing: error), privacy: .public)")
      }
      try? await Task.sleep(for: interval)
    }
  }

  private struct Reading {
    let cpu: Double
    let gpu: Double?
  }

  private let interval: Duration
  private let sample: @Sendable () async throws -> ActivitySample

  private var readings = [Reading]()
}
