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

  package var isRunning: Bool {
    if case .running = phase {
      true
    } else {
      false
    }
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

  var obstacle: DisplayBoostObstacle? {
    if case .waiting(let obstacle) = phase {
      obstacle
    } else {
      nil
    }
  }

  private enum Phase {
    case off
    case waiting(DisplayBoostObstacle)
    case running(Task<Void, Never>)
  }

  private static let key = "display-boost"

  private let defaults: UserDefaults
  @ObservationIgnored private var monitoring: Task<Void, Never>?

  private var phase = Phase.off {
    didSet {
      if case .running(let workload) = oldValue {
        workload.cancel()
      }
    }
  }

  private func monitor() async {
    while !Task.isCancelled {
      if let obstacle = DisplayUse.current().obstacle {
        phase = .waiting(obstacle)
      } else if !isRunning {
        // a 120 hz display reaches its full rate only with jobs submitted at background priority.
        phase = .running(Task(priority: .background) { await runWorkload() })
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
    if isEnabled {
      monitoring = Task { await monitor() }
    } else {
      monitoring = nil
      phase = .off
    }
  }
}
