import AppKit
import SwiftUI

extension View {
  /// swiftui help hit-tests the whole window on every mouse move.
  package func tooltip(_ text: String?) -> some View {
    background(ToolTipRect(text: text).allowsHitTesting(false))
      .accessibilityHint(text ?? "", isEnabled: text != nil)
  }
}

private struct ToolTipRect: NSViewRepresentable {
  let text: String?

  func makeNSView(context _: Context) -> NSView {
    NSView()
  }

  func updateNSView(_ view: NSView, context _: Context) {
    view.toolTip = text
  }
}
