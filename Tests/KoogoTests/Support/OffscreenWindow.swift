import AppKit
import SwiftUI
import Testing

extension NSWindow {
  /// the window sits off every screen so the real cursor cannot reach the hosted view.
  static func offscreen(hosting root: some View, size: CGSize) -> NSWindow {
    let window = NSWindow(
      contentRect: NSRect(origin: CGPoint(x: -100_000, y: -100_000), size: size),
      styleMask: .borderless,
      backing: .buffered,
      defer: false,
    )
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: root)
    window.contentView?.layoutSubtreeIfNeeded()
    return window
  }

  func mouseEvent(_ type: NSEvent.EventType, at location: CGPoint) throws -> NSEvent {
    try #require(
      NSEvent.mouseEvent(
        with: type,
        location: location,
        modifierFlags: [],
        timestamp: 0,
        windowNumber: windowNumber,
        context: nil,
        eventNumber: 0,
        clickCount: 1,
        pressure: 0,
      )
    )
  }
}
