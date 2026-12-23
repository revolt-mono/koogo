import AppKit
import Combine
import KoogoCore
import Observation

@MainActor
@Observable
package final class MouseModel {
  package init(defaults: UserDefaults) {
    storage = PersistedValue(key: "mouse-settings", defaults: defaults)
    settings =
      storage.load()
        ?? MouseSettings(
          lineByLineApps: MouseSettings.terminalApps.filter {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
          }
        )
    isTrusted = AccessibilityPermission.isTrusted
  }

  package func start() {
    Task {
      for await isTrusted in AccessibilityPermission.changes {
        self.isTrusted = isTrusted
      }
    }
    // iterating this publisher's `values` yields the initial list but no later changes.
    runningAppsObserver = NSWorkspace.shared.publisher(for: \.runningApplications).sink { [weak self] _ in
      self?.applyRules()
    }
  }

  enum AccessibilityAccess {
    case untrusted
    case granted
    case stale
  }

  var settings: MouseSettings {
    didSet { settingsDidUpdate(from: oldValue) }
  }

  var access: AccessibilityAccess {
    if !isTrusted {
      .untrusted
    } else if tap.isStopped {
      .stale
    } else {
      .granted
    }
  }

  private let storage: PersistedValue<MouseSettings>
  private let tap = EventTap()
  @ObservationIgnored private var runningAppsObserver: AnyCancellable?

  private var isTrusted: Bool {
    didSet { applyRules() }
  }

  private func settingsDidUpdate(from oldValue: MouseSettings) {
    guard settings != oldValue else {
      return
    }
    storage.save(settings)
    applyRules()
    if settings.isEnabled, !oldValue.isEnabled, !isTrusted {
      AccessibilityPermission.request()
    }
  }

  private func applyRules() {
    guard settings.isEnabled, isTrusted else {
      tap.pause()
      return
    }
    let lineByLineProcesses = settings.lineByLineApps
      .flatMap(NSRunningApplication.runningApplications(withBundleIdentifier:))
      .map(\.processIdentifier)
    tap.run(InputRules(settings: settings, lineByLineProcesses: Set(lineByLineProcesses)))
  }
}
