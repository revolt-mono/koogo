import SwiftUI

extension View {
  package func panelToolbarCapsule() -> some View {
    padding(.horizontal, PanelLayout.cardInset)
      .frame(height: 24)
      .contentShape(.capsule)
      .glassEffect(.regular.interactive(), in: .capsule)
  }
}
