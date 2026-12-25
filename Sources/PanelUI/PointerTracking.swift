import AppKit
import SwiftUI

extension View {
  /// swiftui hover keeps hit-testing the whole window even after removal.
  package func onPointerHover(perform action: @escaping (Bool) -> Void) -> some View {
    background(PointerTracker(options: []) { action($0 != .ended) }.allowsHitTesting(false))
  }

  package func onContinuousPointerHover(perform action: @escaping (HoverPhase) -> Void) -> some View {
    background(PointerTracker(options: .mouseMoved, action: action).allowsHitTesting(false))
  }
}

private struct PointerTracker: NSViewRepresentable {
  final class TrackingView: NSView {
    init(options: NSTrackingArea.Options, action: @escaping (HoverPhase) -> Void) {
      self.options = options
      self.action = action
      super.init(frame: .zero)
      clipsToBounds = true
    }

    required init?(coder _: NSCoder) {
      fatalError("init(coder:) is unavailable")
    }

    var action: (HoverPhase) -> Void

    override var isFlipped: Bool {
      true
    }

    override func updateTrackingAreas() {
      super.updateTrackingAreas()
      for area in trackingAreas { removeTrackingArea(area) }
      addTrackingArea(NSTrackingArea(rect: .zero, options: options, owner: self))

      guard let window else { return exit() }
      let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
      if !visibleRect.contains(point) {
        exit()
      } else if isInside {
        move(to: point)
      } else {
        enter(at: point)
      }
    }

    override func mouseEntered(with event: NSEvent) {
      enter(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseMoved(with event: NSEvent) {
      move(to: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with _: NSEvent) {
      exit()
    }

    private let options: NSTrackingArea.Options
    private var isInside = false

    private func enter(at point: CGPoint) {
      guard !isInside else { return }
      isInside = true
      action(.active(point))
    }

    private func move(to point: CGPoint) {
      guard isInside, options.contains(.mouseMoved) else { return }
      action(.active(point))
    }

    private func exit() {
      guard isInside else { return }
      isInside = false
      action(.ended)
    }
  }

  let options: NSTrackingArea.Options
  let action: (HoverPhase) -> Void

  func makeNSView(context _: Context) -> TrackingView {
    TrackingView(options: options.union([.mouseEnteredAndExited, .activeAlways, .inVisibleRect]), action: action)
  }

  func updateNSView(_ view: TrackingView, context _: Context) {
    view.action = action
  }
}
