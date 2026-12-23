import SwiftUI

extension View {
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
