import AppKit
import PanelUI
import SwiftUI
import Testing

@MainActor
struct PointerTrackingTests {
  @Test
  func `reports moves in top left local space and crosses once`() throws {
    var phases = [HoverPhase]()
    let window = NSWindow.offscreen(
      hosting: Color.clear.onContinuousPointerHover { phases.append($0) },
      size: CGSize(width: 100, height: 50),
    )
    let tracker = try #require(window.contentView.map(innermostView))

    tracker.mouseEntered(with: try crossing(.mouseEntered, at: CGPoint(x: 10, y: 40), in: window))
    tracker.mouseEntered(with: try crossing(.mouseEntered, at: CGPoint(x: 20, y: 40), in: window))
    tracker.mouseMoved(with: try window.mouseEvent(.mouseMoved, at: CGPoint(x: 30, y: 20)))
    tracker.mouseExited(with: try crossing(.mouseExited, at: CGPoint(x: 30, y: 60), in: window))
    tracker.mouseExited(with: try crossing(.mouseExited, at: CGPoint(x: 30, y: 60), in: window))

    #expect(phases == [.active(CGPoint(x: 10, y: 10)), .active(CGPoint(x: 30, y: 30)), .ended])
  }

  @Test
  func `follows a view that slides under a still pointer`() throws {
    var phases = [HoverPhase]()
    let window = StillPointerWindow.offscreen(
      hosting: Color.clear.onContinuousPointerHover { phases.append($0) },
      size: CGSize(width: 100, height: 50),
    )
    let tracker = try #require(window.contentView.map(innermostView))

    for offset in [20, 60, 120] {
      window.setFrameOrigin(CGPoint(x: -offset, y: -40))
      tracker.updateTrackingAreas()
    }

    #expect(phases == [.active(CGPoint(x: 20, y: 10)), .active(CGPoint(x: 60, y: 10)), .ended])
  }

  @Test
  func `tracks no further than the view inside a larger host`() throws {
    let window = NSWindow.offscreen(
      hosting: Color.clear.frame(width: 20, height: 10).onPointerHover { _ in },
      size: CGSize(width: 100, height: 50),
    )
    let tracker = try #require(window.contentView.map(innermostView))

    #expect(tracker.visibleRect.size == CGSize(width: 20, height: 10))
  }

  private func crossing(_ type: NSEvent.EventType, at point: CGPoint, in window: NSWindow) throws -> NSEvent {
    try #require(
      NSEvent.enterExitEvent(
        with: type,
        location: point,
        modifierFlags: [],
        timestamp: 0,
        windowNumber: window.windowNumber,
        context: nil,
        eventNumber: 0,
        trackingNumber: 0,
        userData: nil,
      )
    )
  }

  private func innermostView(in view: NSView) -> NSView {
    view.subviews.first.map(innermostView) ?? view
  }
}

/// the real pointer can move while the test runs.
private final class StillPointerWindow: NSWindow {
  override var mouseLocationOutsideOfEventStream: NSPoint {
    convertPoint(fromScreen: .zero)
  }
}
