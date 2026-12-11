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
  func `resizing the inbox from loading to the first provider keeps the insertion point`() throws {
    let inbox = InboxModel(defaults: try scratch.makeIsolatedDefaults())
    let host = NSHostingView(rootView: InboxPage().environment(inbox))
    let window = NSWindow(
      contentRect: NSRect(x: -100_000, y: -100_000, width: 320, height: 144),
      styleMask: .borderless,
      backing: .buffered,
      defer: false,
    )
    window.contentView = host
    host.layoutSubtreeIfNeeded()

    func editor(in view: NSView) -> NSTextView? {
      if let input = view as? NSTextView {
        return input
      }
      return view.subviews.lazy.compactMap(editor).first
    }
    let input = try #require(editor(in: host))
    try #require(window.makeFirstResponder(input))
    input.insertText("one three", replacementRange: NSRange(location: 0, length: 0))
    input.setSelectedRange(NSRange(location: 4, length: 0))

    window.setContentSize(NSSize(width: 320, height: 339))
    host.layoutSubtreeIfNeeded()
    let focused = try #require(window.firstResponder as? NSTextView)
    focused.insertText("two ", replacementRange: focused.selectedRange())
    #expect(focused.string == "one two three")
  }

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
