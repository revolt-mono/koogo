import Foundation
import PanelUI
import SwiftUI

struct DailyUsageDetail: View {
  let day: UsageDaySnapshot

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: PanelLayout.columnGap * panelScale) {
      UsageColumn(title: day.date.formatted(.displayDay), usage: day.usage)

      VStack(spacing: 2 * panelScale) {
        ForEach(day.models.prefix(3), id: \.modelName) { model in
          HStack(spacing: 8 * panelScale) {
            Text(model.modelName)
              .foregroundStyle(.secondary)
              .frame(width: 80 * panelScale, alignment: .leading)

            UsageShareBar(share: model.usage.cost.share(of: day.usage.cost))

            Text(model.usage.cost.usd.formatted(.usd))
              .frame(width: 48 * panelScale, alignment: .trailing)
          }
          .frame(height: 12.5 * panelScale)
        }
      }
      .scaledFont(.panelCaption)
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .frame(width: 176 * panelScale)
    }
  }

  @Environment(\.panelScale) private var panelScale
}
