import PanelUI
import SwiftUI

struct UsageColumn: View {
  let title: String
  let usage: UsagePeriodSnapshot

  var body: some View {
    VStack(alignment: .leading, spacing: 2 * panelScale) {
      Text(title)
        .foregroundStyle(.secondary)

      Text(usage.cost.usd.formatted(.usd))
        .scaledFont(.panelTitle)

      Text("\(usage.processedTokens.formatted(.compactTokens)) tokens")
        .foregroundStyle(.secondary)
    }
    .scaledFont(.panelCaption)
    .monospacedDigit()
    .lineLimit(1)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @Environment(\.panelScale) private var panelScale
}
