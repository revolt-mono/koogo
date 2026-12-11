import AppKit
import BreakReminder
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
    // appkit's undocumented autofill heuristics spawn a resident system helper on the first text view focus, and
    // koogo's text inputs never autofill.
    let defaults = UserDefaults.standard
    defaults.register(defaults: ["NSAutoFillHeuristicsEnabled": false])
    let models = AppModels(defaults: defaults)
    models.breakReminder.start()
    models.usage.refresh(models.preferences.usageProviders)
    models.quota.refresh(models.preferences.quotaProviders)
    models.update.start()
    models.mouse.start()
    models.keepAwake.start()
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
