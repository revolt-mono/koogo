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
  package init(@ContentBuilder label: @escaping (Bool) -> Label, @ContentBuilder content: @escaping () -> Content) {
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
      event.independentClick(in: view)
    }
    .popover(isPresented: $isPresented, arrowEdge: .trailing) {
      content()
        .font(.system(size: 11, weight: .medium))
        .frame(width: 264, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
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

  private let label: (Bool) -> Label
  private let content: () -> Content
}
