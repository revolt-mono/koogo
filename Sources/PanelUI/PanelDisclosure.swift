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
    @ContentBuilder label: @escaping (Bool) -> Label,
    @ContentBuilder content: @escaping () -> Content,
  ) {
    self.label = label
    self.content = content
  }

  package var body: some View {
    Button {
      isPresented.toggle()
    } label: {
      label(isPresented)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityValue(isPresented ? "Expanded" : "Collapsed")
    .onLocalEvent([.leftMouseDown, .leftMouseUp]) { event, view in
      // the press that dismissed the popover would otherwise reach the button and reopen it.
      event.timestamp == dismissedAt && event.isInside(view) ? nil : event.independentClick(in: view)
    }
    .onGeometryChange(for: PopoverAnchor.self, of: PopoverAnchor.init) {
      anchor = $0
    }
    .popover(
      isPresented: Binding(get: { isPresented }, set: didSetPresentation),
      attachmentAnchor: .rect(.rect(anchor.rect)),
      arrowEdge: anchor.arrowEdge,
    ) {
      content()
        .font(.panelCaption)
        .frame(width: 264, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(PanelLayout.popoverInset)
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

  @State private var isPresented = false
  @State private var dismissedAt: TimeInterval?
  @State private var anchor = PopoverAnchor()

  private let label: (Bool) -> Label
  private let content: () -> Content

  private func didSetPresentation(_ isPresented: Bool) {
    self.isPresented = isPresented
    dismissedAt = isPresented ? nil : NSApp.currentEvent?.timestamp
  }
}

/// appkit swallows clicks inside the anchor, so the anchor must not cover any button.
private struct PopoverAnchor: Equatable {
  init() {
    rect = .zero
    arrowEdge = .bottom
  }

  init(_ geometry: GeometryProxy) {
    let size = geometry.size
    if let card = geometry.bounds(of: .panelCard) {
      rect = CGRect(x: card.maxX - 1, y: 0, width: 1, height: size.height)
      arrowEdge = .trailing
    } else {
      rect = CGRect(x: 0, y: size.height, width: size.width, height: 1)
      arrowEdge = .bottom
    }
  }

  let rect: CGRect
  let arrowEdge: Edge
}
