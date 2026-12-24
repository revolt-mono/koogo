import AppKit
import Inbox
import KoogoCore
import PanelUI
import SwiftUI
import Testing
import Update
import Usage

@testable import Activity
@testable import BreakReminder
@testable import Panel
@testable import Providers
@testable import Quota

struct PanelViewTests {
  @Test @MainActor
  func `the panel opens at its final height, refreshes every shown provider and samples no activity`() async throws {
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
    let host = NSHostingController(rootView: panel)
    expectOpeningAtFinalHeight(host)
    try await Poll.until { usage.snapshot != nil }
    expectOpeningAtFinalHeight(NSHostingController(rootView: panel))
    #expect(usage.snapshot?.providers[.codex] == nil)
    #expect(usage.snapshot?.todayTokens(.claude) == 0)

    try await Poll.until { QuotaProvider.allCases.allSatisfy { !quota.statuses[$0].isBusy } }
    #expect(quota.statuses[.codex] == .unread)
    #expect(quota.statuses[.claude].latest == .unavailable(.binaryNotFound))
    #expect(activitySamples.value == 0)
  }

  @Test(arguments: [
    (points: CGSize(width: 1_920, height: 1_080), millimeters: CGSize(width: 597, height: 336), panelWidth: 320),
    (points: CGSize(width: 2_560, height: 1_440), millimeters: CGSize(width: 599, height: 330), panelWidth: 427),
    (points: CGSize(width: 2_560, height: 1_440), millimeters: CGSize(width: 697, height: 392), panelWidth: 365),
    (points: CGSize(width: 1_512, height: 982), millimeters: CGSize(width: 302, height: 196), panelWidth: 320),
  ])
  func `the panel keeps its physical size on denser displays without outgrowing a laptop`(
    points: CGSize,
    millimeters: CGSize,
    panelWidth: CGFloat,
  ) {
    #expect(PanelLayout.width * PanelDisplay.scale(points: points, millimeters: millimeters) == panelWidth)
  }

  private let scratch = Scratch()

  /// a menu bar window opens at the first height its content accepts and shows every later correction.
  @MainActor
  private func expectOpeningAtFinalHeight(
    _ host: NSHostingController<some View>,
    sourceLocation: SourceLocation = #_sourceLocation,
  ) {
    let openingSize = host.sizeThatFits(in: CGSize(width: 320, height: 0))
    host.view.layoutSubtreeIfNeeded()
    #expect(openingSize == host.sizeThatFits(in: CGSize(width: 320, height: 10_000)), sourceLocation: sourceLocation)
  }
}
