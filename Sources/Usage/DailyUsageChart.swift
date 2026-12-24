import PanelUI
import SwiftUI

struct DailyUsageChart: View {
  let days: [UsageDaySnapshot]

  @Binding var hoveredIndex: Int?

  var body: some View {
    let peakCost = Double(days.lazy.map(\.usage.cost).max()?.rawValue ?? 0)

    GeometryReader { geometry in
      DotMatrixChart(
        values: days.map { peakCost > 0 ? Double($0.usage.cost.rawValue) / peakCost : 0 },
        highlightedColumn: hoveredIndex,
      )
      .onContinuousPointerHover { phase in
        hoveredIndex =
          if case .active(let point) = phase {
            min(max(Int(point.x / geometry.size.width * CGFloat(days.count)), 0), days.count - 1)
          } else {
            nil
          }
      }
    }
    .frame(height: DotMatrixChart.height * panelScale)
    .motionAnimation(.smooth(duration: 0.35), value: days)
  }

  @Environment(\.panelScale) private var panelScale
}
