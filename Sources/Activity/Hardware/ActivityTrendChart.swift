import PanelUI
import SwiftUI

struct ActivityTrendChart: View {
  let trend: [Double]

  var body: some View {
    GeometryReader { geometry in
      let columns = DotMatrixChart.columns(fitting: geometry.size.width / panelScale)
      let shown = trend.suffix(columns)
      DotMatrixChart(values: Array(repeating: 0, count: columns - shown.count) + shown)
    }
    .frame(height: DotMatrixChart.height * panelScale)
  }

  @Environment(\.panelScale) private var panelScale
}
