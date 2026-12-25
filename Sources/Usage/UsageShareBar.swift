import Foundation
import PanelUI
import SwiftUI

struct UsageShareBar: View {
  let share: Decimal

  var body: some View {
    Color.panelLabel
      .scaleEffect(x: NSDecimalNumber(decimal: share).doubleValue, anchor: .leading)
      .background(Color.panelLabel.opacity(0.1))
      .clipShape(.capsule)
      .frame(height: 2 * panelScale)
      .accessibilityHidden(true)
  }

  @Environment(\.panelScale) private var panelScale
}

extension Picodollars {
  func share(of total: Self) -> Decimal {
    total == .zero ? 0 : usd / total.usd
  }
}
