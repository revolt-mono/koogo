import AppKit
import Inbox
import PanelUI
import SwiftUI
import Testing
import Usage

@testable import Activity
@testable import Panel
@testable import Providers
@testable import Quota

@MainActor
struct PanelPagerTests {
  @Test
  func `the shown page stays in view when the panel scale changes`() async throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let workspace = try UsageTestWorkspace()
    let preferences = ProviderPreferences(defaults: defaults)
    let usage = UsageModel(pipeline: workspace.makePipeline(), now: { UsageFixture.timestamp })
    let quota = QuotaModel(sources: .missingExecutables)
    let activity = ActivityModel { ActivitySample.stub() }
    let inbox = InboxModel(defaults: defaults)

    func pager(scale: CGFloat) -> some View {
      PanelPager()
        .environment(\.panelScale, scale)
        .environment(preferences)
        .environment(usage)
        .environment(quota)
        .environment(activity)
        .environment(inbox)
    }

    let window = NSWindow.offscreen(hosting: AnyView(pager(scale: 1)), size: CGSize(width: PanelLayout.width, height: 600))
    // swiftui ignores mouse events in a window that was never ordered in.
    window.orderFrontRegardless()
    defer { window.close() }
    let host = try #require(window.contentView as? NSHostingView<AnyView>)
    let input = try #require(host.firstDescendant(NSTextView.self))
    func isInboxShown(at scale: CGFloat) -> Bool {
      input.convert(input.bounds, to: nil).minX == (PanelLayout.inset + PanelLayout.cardInset) * scale
    }

    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      window.sendEvent(try window.mouseEvent(type, at: CGPoint(x: 178, y: 13)))
    }
    try await Poll.until { isInboxShown(at: 1) }

    for scale in [1.5, 1] {
      host.rootView = AnyView(pager(scale: scale))
      window.setContentSize(CGSize(width: PanelLayout.width * scale, height: 600))
      try await Poll.until { isInboxShown(at: scale) }
    }
  }

  private let scratch = Scratch()
}
