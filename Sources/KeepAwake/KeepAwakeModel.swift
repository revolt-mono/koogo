import Foundation
import IOKit.pwr_mgt
import KoogoCore
import Observation
import os

/// blocking idle display sleep also blocks idle system sleep.
@MainActor
@Observable
package final class KeepAwakeModel {
  package init(defaults: UserDefaults) {
    self.defaults = defaults
  }

  package func start() {
    hold(defaults.bool(forKey: Self.key))
  }

  var isEnabled: Bool {
    get {
      access(keyPath: \.isEnabled)
      return assertion != nil
    }
    set {
      defaults.set(newValue, forKey: Self.key)
      hold(newValue)
    }
  }

  private static let key = "keep-awake"

  private let defaults: UserDefaults
  @ObservationIgnored private var assertion: DisplaySleepAssertion?

  private func hold(_ isHeld: Bool) {
    withMutation(keyPath: \.isEnabled) {
      if !isHeld {
        assertion = nil
      } else if assertion == nil {
        assertion = DisplaySleepAssertion()
      }
    }
  }
}

private struct DisplaySleepAssertion: ~Copyable {
  init?() {
    var id = IOPMAssertionID(0)
    let status = IOPMAssertionCreateWithName(
      kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
      IOPMAssertionLevel(kIOPMAssertionLevelOn),
      "Koogo keeps the Mac awake" as CFString,
      &id,
    )
    guard status == kIOReturnSuccess else {
      Logger.keepAwake.warning("could not create keep awake assertion: \(status, privacy: .public)")
      return nil
    }
    self.id = id
  }

  deinit {
    IOPMAssertionRelease(id)
  }

  private let id: IOPMAssertionID
}
