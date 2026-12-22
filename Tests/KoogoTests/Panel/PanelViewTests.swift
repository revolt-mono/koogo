import AppKit
import Inbox
import KoogoCore
import Panel
import SwiftUI
import Testing
import Update
import Usage

@testable import Activity
@testable import BreakReminder
@testable import Providers
@testable import Quota

struct PanelViewTests {
  @Test @MainActor
  func `opening the panel refreshes usage and quota for every shown provider and samples no activity`() async throws {
    let workspace = try UsageTestWorkspace()
    try workspace.write(CodexLog.session(input: 700, output: 300), to: workspace.codexSessions.appending(path: "log.jsonl"))
    let defaults = try scratch.makeIsolatedDefaults()
    let preferences = ProviderPreferences(defaults: defaults)
    preferences[isUsageEnabled: .codex] = false
    let usage = UsageModel(pipeline: workspace.makePipeline(), now: { UsageFixture.timestamp })
    let quota = QuotaModel(sources: .missingExecutables)
    let activitySamples = Counter()
    let activity = ActivityModel {
      activitySamples.increment()
      return ActivitySample.stub()
    }
    let reminder = BreakReminderModel(
      notifications: BreakReminderTestNotifications(),
      defaults: defaults,
      now: { UsageFixture.timestamp },
    )
    let panel = PanelView()
      .environment(preferences)
      .environment(usage)
      .environment(quota)
      .environment(activity)
      .environment(reminder)
      .environment(InboxModel(defaults: defaults))
      .environment(UpdateModel())
    let host = NSHostingView(rootView: panel)
    host.layoutSubtreeIfNeeded()
    try await Poll.until { usage.snapshot != nil }
    #expect(usage.snapshot?.providers[.codex] == nil)
    #expect(usage.snapshot?.todayTokens(.claude) == 0)

    try await Poll.until { QuotaProvider.allCases.allSatisfy { !quota.statuses[$0].isBusy } }
    #expect(quota.statuses[.codex] == .unread)
    #expect(quota.statuses[.claude].latest == .unavailable(.binaryNotFound))
    #expect(activitySamples.value == 0)
  }

  private let scratch = Scratch()
}
