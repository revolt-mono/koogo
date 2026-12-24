import SwiftUI

extension View {
  package func panelToolbarCapsule() -> some View {
    modifier(PanelToolbarCapsule())
  }
}

private struct PanelToolbarCapsule: ViewModifier {
  func body(content: Content) -> some View {
    content
      .padding(.horizontal, PanelLayout.cardInset * panelScale)
      .frame(height: 24 * panelScale)
      .contentShape(.capsule)
      .glassEffect(.regular.interactive(), in: .capsule)
  }

  @Environment(\.panelScale) private var panelScale
}
