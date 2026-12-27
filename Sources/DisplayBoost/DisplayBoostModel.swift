import Foundation
import KoogoCore
import Observation
import os

@MainActor
@Observable
package final class DisplayBoostModel {
  package init(defaults: UserDefaults) {
    self.defaults = defaults
    isEnabled = defaults.bool(forKey: Self.key)
  }

  package func start() {
    updateMonitoring()
  }

  var isEnabled: Bool {
    didSet {
      defaults.set(isEnabled, forKey: Self.key)
      updateMonitoring()
    }
  }

  private static let key = "display-boost"

  private let defaults: UserDefaults
  @ObservationIgnored private var monitoring: Task<Void, Never>?

  private func monitor() async {
    var workload: Task<Void, Never>?
    defer { workload?.cancel() }
    while !Task.isCancelled {
      if DisplayUse.current().needsBoost {
        // a 120 hz display reaches its full rate only with jobs submitted at background priority.
        workload = workload ?? Task(priority: .background) { await runWorkload() }
      } else {
        workload?.cancel()
        workload = nil
      }
      try? await Task.sleep(for: .seconds(10))
    }
  }

  private func runWorkload() async {
    let activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "Koogo keeps the GPU active for the external display",
    )
    defer { ProcessInfo.processInfo.endActivity(activity) }
    do {
      try await GPUWorkload.run()
    } catch {
      Logger.displayBoost.error("gpu workload stopped: \(error, privacy: .public)")
      isEnabled = false
    }
  }

  private func updateMonitoring() {
    monitoring?.cancel()
    monitoring = isEnabled ? Task { await monitor() } : nil
  }
}
