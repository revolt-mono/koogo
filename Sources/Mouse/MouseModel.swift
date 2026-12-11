import AppKit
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
    Task {
      let activations = NSWorkspace.shared.notificationCenter.notifications(
        named: NSWorkspace.didActivateApplicationNotification
      )
      for await _ in activations {
        applyRules()
      }
    }
    applyRules()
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
    if settings.isEnabled, isTrusted {
      tap.run(InputRules(settings, frontmostApp: NSWorkspace.shared.frontmostApplication?.bundleIdentifier))
    } else {
      tap.pause()
    }
  }
}
