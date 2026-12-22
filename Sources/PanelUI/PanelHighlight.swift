import SwiftUI

extension View {
  /// a button takes clicks only within its label's frame, so the label grows and `panelHighlightOutset` gives the space
  /// back outside the button.
  package func panelHighlight(_ isHighlighted: Bool) -> some View {
    padding(.horizontal, outset.width)
      .padding(.vertical, outset.height)
      .background(.white.opacity(isHighlighted ? 0.08 : 0), in: .rect(cornerRadius: 8))
      .contentShape(.rect)
  }

  package func panelHighlightOutset() -> some View {
    padding(.horizontal, -outset.width)
      .padding(.vertical, -outset.height)
  }
}

private let outset = CGSize(width: 6, height: 4)
