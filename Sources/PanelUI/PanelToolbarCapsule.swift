import SwiftUI

extension View {
  package func panelToolbarCapsule(tint: Color? = nil) -> some View {
    modifier(PanelToolbarCapsule(tint: tint))
  }
}

private struct PanelToolbarCapsule: ViewModifier {
  let tint: Color?

  func body(content: Content) -> some View {
    content
      .padding(.horizontal, PanelLayout.cardInset * panelScale)
      .frame(height: 24 * panelScale)
      .contentShape(.capsule)
      .glassEffect(.regular.tint(tint).interactive(), in: .capsule)
  }

  @Environment(\.panelScale) private var panelScale
}
