import Activity
import BreakReminder
import DisplayBoost
import Inbox
import KeepAwake
import Mouse
import PanelUI
import Providers
import Quota
import SwiftUI
import Update
import Usage

@MainActor
struct AppModels {
  init(defaults: UserDefaults) {
    preferences = ProviderPreferences(defaults: defaults)
    breakReminder = BreakReminderModel(defaults: defaults)
    inbox = InboxModel(defaults: defaults)
    mouse = MouseModel(defaults: defaults)
    keepAwake = KeepAwakeModel(defaults: defaults)
    displayBoost = DisplayBoostModel(defaults: defaults)
  }

  let usage = UsageModel()
  let quota = QuotaModel()
  let update = UpdateModel()
  let activity = ActivityModel()
  let preferences: ProviderPreferences
  let breakReminder: BreakReminderModel
  let inbox: InboxModel
  let mouse: MouseModel
  let keepAwake: KeepAwakeModel
  let displayBoost: DisplayBoostModel
}

extension View {
  func sceneRoot(_ models: AppModels) -> some View {
    environment(models.preferences)
      .environment(models.usage)
      .environment(models.quota)
      .environment(models.update)
      .environment(models.breakReminder)
      .environment(models.inbox)
      .environment(models.activity)
      .environment(models.mouse)
      .environment(models.keepAwake)
      .environment(models.displayBoost)
      .fontDesign(.rounded)
      .environment(\.locale, .display)
  }
}
