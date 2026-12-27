import AppKit
import SwiftUI
import Testing

@testable import PanelUI

@MainActor
struct PanelDisclosureTests {
  @Test
  func `each trigger press is independent and preserves event metadata`() {
    let fixture = Fixture()
    defer { fixture.window.close() }
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      for count in [2, 3] {
        let original = fixture.event(type: type, count: count)
        let result = original.independentClick(in: fixture.anchor)

        #expect(result.clickCount == 1)
        #expect(result.type == original.type)
        #expect(result.locationInWindow == original.locationInWindow)
        #expect(result.windowNumber == original.windowNumber)
        #expect(result.eventNumber == original.eventNumber)
        #expect(result.timestamp == original.timestamp)
        #expect(result.modifierFlags == original.modifierFlags)
        #expect(result.pressure == original.pressure)
      }
    }
  }

  @Test
  func `events that are not repeated clicks on the visible trigger pass through unchanged`() {
    let fixture = Fixture()
    let other = Fixture()
    defer {
      fixture.window.close()
      other.window.close()
    }
    let repeated = fixture.event()
    let passed = [
      fixture.event(count: 1),
      fixture.event(location: NSPoint(x: 250, y: 150)),
      other.event(),
    ]
    for event in passed {
      #expect(event.independentClick(in: fixture.anchor) === event)
    }

    fixture.anchor.isHidden = true
    #expect(repeated.independentClick(in: fixture.anchor) === repeated)
    fixture.anchor.isHidden = false
    fixture.anchor.removeFromSuperview()
    #expect(repeated.independentClick(in: fixture.anchor) === repeated)
  }
}

@MainActor
private struct Fixture {
  init() {
    window = .offscreen(hosting: Color.clear, size: CGSize(width: 300, height: 200))
    anchor = NSView(frame: NSRect(x: 40, y: 80, width: 100, height: 40))
    window.contentView?.addSubview(anchor)
  }

  let window: NSWindow
  let anchor: NSView

  func event(
    type: NSEvent.EventType = .leftMouseDown,
    count: Int = 2,
    location: NSPoint = NSPoint(x: 70, y: 100),
  ) -> NSEvent {
    ClickEvent(window: window, type: type, count: count, location: location)
  }
}

/// appkit finds the window of a real event through the window server, which headless runs lack.
private final class ClickEvent: NSEvent {
  init(window: NSWindow, type: NSEvent.EventType, count: Int, location: NSPoint) {
    clickedWindow = window
    clickType = type
    clicks = count
    clickLocation = location
    super.init()
  }

  @available(*, unavailable)
  required init?(coder _: NSCoder) {
    fatalError("init(coder:) is unavailable")
  }

  override var window: NSWindow? {
    clickedWindow
  }

  override var type: NSEvent.EventType {
    clickType
  }

  override var clickCount: Int {
    clicks
  }

  override var locationInWindow: NSPoint {
    clickLocation
  }

  override var modifierFlags: NSEvent.ModifierFlags {
    .shift
  }

  override var timestamp: TimeInterval {
    123
  }

  override var windowNumber: Int {
    7
  }

  override var eventNumber: Int {
    42
  }

  override var pressure: Float {
    0.5
  }

  private let clickedWindow: NSWindow
  private let clickType: NSEvent.EventType
  private let clicks: Int
  private let clickLocation: NSPoint
}
