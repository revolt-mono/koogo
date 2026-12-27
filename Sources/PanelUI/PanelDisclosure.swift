import AppKit
import SwiftUI

extension NSEvent {
  @MainActor
  func independentClick(in view: NSView) -> NSEvent {
    guard clickCount > 1, isInside(view) else { return self }
    return NSEvent.mouseEvent(
      with: type,
      location: locationInWindow,
      modifierFlags: modifierFlags,
      timestamp: timestamp,
      windowNumber: windowNumber,
      context: nil,
      eventNumber: eventNumber,
      clickCount: 1,
      pressure: pressure,
    ) ?? self
  }
}

package struct PanelDisclosure<Label: View, Content: View>: View {
  package init(
    onDismiss: @escaping () -> Void = { },
    @ContentBuilder label: @escaping (Bool) -> Label,
    @ContentBuilder content: @escaping () -> Content,
  ) {
    self.onDismiss = onDismiss
    self.label = label
    self.content = content
  }

  package var body: some View {
    let anchor = trigger.popoverAnchor(on: cardSide)

    Button {
      cardSide = trigger.cardSideWithRoom(for: popoverWidth, in: triggerView)
      isPresented.toggle()
    } label: {
      label(isPresented)
        .contentShape(.rect)
    }
    .buttonStyle(.panel)
    .accessibilityValue(isPresented ? "Expanded" : "Collapsed")
    .onLocalEvent([.leftMouseDown, .leftMouseUp]) { event, view in
      // the press that dismissed the popover would otherwise reach the button and reopen it.
      event.timestamp == dismissedAt && event.isInside(view) ? nil : event.independentClick(in: view)
    }
    .onGeometryChange(for: TriggerGeometry.self) {
      TriggerGeometry(size: $0.size, card: $0.bounds(of: .panelCard))
    } action: {
      trigger = $0
    }
    .nativeBackground(triggerView)
    .popover(
      isPresented: Binding(get: { isPresented }, set: didSetPresentation),
      attachmentAnchor: .rect(.rect(anchor.rect)),
      arrowEdge: anchor.arrowEdge,
    ) {
      content()
        .scaledFont(.panelCaption)
        .fixedSize(horizontal: false, vertical: true)
        .padding(PanelLayout.popoverInset * panelScale)
        .frame(width: popoverWidth, alignment: .leading)
        .onDisappear {
          // a popover reopened during the closing animation appears before the old content disappears.
          if !isPresented {
            onDismiss()
          }
        }
    }
    .onScrollVisibilityChange(threshold: 0.1) { isVisible in
      if !isVisible {
        isPresented = false
      }
    }
    .onDisappear {
      isPresented = false
    }
  }

  @Environment(\.panelScale) private var panelScale
  @State private var isPresented = false
  @State private var dismissedAt: TimeInterval?
  @State private var trigger = TriggerGeometry()
  @State private var triggerView = NSView()
  @State private var cardSide = HorizontalEdge.trailing

  private let onDismiss: () -> Void
  private let label: (Bool) -> Label
  private let content: () -> Content

  private var popoverWidth: CGFloat {
    PanelLayout.popoverWidth * panelScale
  }

  private func didSetPresentation(_ isPresented: Bool) {
    self.isPresented = isPresented
    dismissedAt = isPresented ? nil : NSApp.currentEvent?.timestamp
  }
}

private struct TriggerGeometry: Equatable {
  var size = CGSize.zero
  var card: CGRect?

  /// appkit swallows clicks inside the popover anchor.
  func popoverAnchor(on cardSide: HorizontalEdge) -> (rect: CGRect, arrowEdge: Edge) {
    guard let card else {
      return (CGRect(x: 0, y: size.height, width: size.width, height: 1), .bottom)
    }
    return switch cardSide {
    case .leading:
      (CGRect(x: card.minX, y: 0, width: 1, height: size.height), .leading)
    case .trailing:
      (CGRect(x: card.maxX - 1, y: 0, width: 1, height: size.height), .trailing)
    }
  }

  /// appkit flips a popover over the card unless the popover fits with 13 points for an arrow on both sides.
  @MainActor
  func cardSideWithRoom(for popoverWidth: CGFloat, in view: NSView) -> HorizontalEdge {
    guard let card, let window = view.window, let screen = window.screen else { return .trailing }
    let room = screen.visibleFrame.maxX - window.convertToScreen(view.convert(card, to: nil)).maxX
    return room < popoverWidth + 2 * 13 ? .leading : .trailing
  }
}
