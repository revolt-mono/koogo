import SwiftUI

extension View {
  package func panelToolbarCapsule(tint: Color? = nil, isInteractive: Bool = true) -> some View {
    modifier(PanelToolbarCapsule(tint: tint, isInteractive: isInteractive))
  }
}

private struct PanelToolbarCapsule: ViewModifier {
  let tint: Color?
  let isInteractive: Bool

  func body(content: Content) -> some View {
    content
      .padding(.horizontal, 8 * panelScale)
      .frame(height: 24 * panelScale)
      .contentShape(.capsule)
      .glassEffect(.regular.tint(tint).interactive(isInteractive), in: .capsule)
  }

  @Environment(\.panelScale) private var panelScale
}
