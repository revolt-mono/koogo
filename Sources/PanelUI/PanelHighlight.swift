import SwiftUI

extension View {
  package func panelHighlight(_ isHighlighted: Bool) -> some View {
    modifier(PanelHighlight(isHighlighted: isHighlighted))
  }

  package func panelHighlightOutset() -> some View {
    modifier(PanelHighlightOutset())
  }
}

private let outset = CGSize(width: 6, height: 4)

private struct PanelHighlight: ViewModifier {
  let isHighlighted: Bool

  func body(content: Content) -> some View {
    content
      .padding(.horizontal, outset.width * panelScale)
      .padding(.vertical, outset.height * panelScale)
      .background(.white.opacity(isHighlighted ? 0.08 : 0), in: .rect(cornerRadius: 8 * panelScale))
      .contentShape(.rect)
  }

  @Environment(\.panelScale) private var panelScale
}

private struct PanelHighlightOutset: ViewModifier {
  func body(content: Content) -> some View {
    content
      .padding(.horizontal, -outset.width * panelScale)
      .padding(.vertical, -outset.height * panelScale)
  }

  @Environment(\.panelScale) private var panelScale
}
