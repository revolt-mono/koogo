import AppKit
import BreakReminder
import DisplayBoost
import KeepAwake
import Mouse
import Panel
import Providers
import Quota
import Settings
import SwiftUI
import Update
import Usage

struct KoogoApp: App {
  init() {
    NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    // appkit starts a resident autofill helper when a text view first gains focus.
    let defaults = UserDefaults.standard
    defaults.register(defaults: ["NSAutoFillHeuristicsEnabled": false])
    let models = AppModels(defaults: defaults)
    models.breakReminder.start()
    models.usage.refresh(models.preferences.usageProviders)
    models.quota.refresh(models.preferences.quotaProviders)
    models.update.start()
    models.mouse.start()
    models.keepAwake.start()
    models.displayBoost.start()
    _models = State(initialValue: models)
  }

  var body: some Scene {
    MenuBarExtra {
      PanelView()
        .sceneRoot(models)
    } label: {
      Image(systemName: "chart.bar.xaxis")
    }
    .menuBarExtraStyle(.window)

    Settings {
      SettingsView()
        .sceneRoot(models)
    }
    .windowResizability(.contentSize)
  }

  @State private var models: AppModels
}
