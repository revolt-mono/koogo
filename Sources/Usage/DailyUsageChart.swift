import PanelUI
import SwiftUI

struct DailyUsageChart: View {
  let days: [UsageDaySnapshot]

  @Binding var hover: DailyUsageHover

  var body: some View {
    let peakCost = Double(days.lazy.map(\.usage.cost).max()?.rawValue ?? 0)

    GeometryReader { geometry in
      DotMatrixChart(
        values: days.map { peakCost > 0 ? Double($0.usage.cost.rawValue) / peakCost : 0 },
        highlightedColumn: hover.day,
      )
      .onContinuousPointerHover { phase in
        switch phase {
        case .active(let point):
          hover.move(
            to: DailyUsageHover.Dot(
              day: min(max(Int(point.x / geometry.size.width * CGFloat(days.count)), 0), days.count - 1),
              row: Int(point.y / geometry.size.height * CGFloat(DotMatrixChart.rows)),
            )
          )

        case .ended:
          hover = .outside
        }
      }
    }
    .frame(height: DotMatrixChart.height * panelScale)
    .motionAnimation(.smooth(duration: 0.35), value: days)
    .task(id: hover) {
      await presentAfterDwell()
    }
  }

  @Environment(\.panelScale) private var panelScale

  private func presentAfterDwell() async {
    guard
      case .dwelling(let dot) = hover,
      (try? await Task.sleep(for: .milliseconds(150))) != nil,
      hover == .dwelling(on: dot)
    else { return }
    hover = .presenting(day: dot.day)
  }
}
