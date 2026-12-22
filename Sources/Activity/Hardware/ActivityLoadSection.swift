import PanelUI
import SwiftUI

struct ActivityLoadSection: View {
  let title: String
  let systemImage: String
  let hardware: String
  let load: Double
  let details: KeyValuePairs<String, String>
  let trend: [Double]

  var body: some View {
    PanelSection(title, systemImage: systemImage, detail: hardware) {
      VStack(alignment: .leading, spacing: 12) {
        VStack(alignment: .leading, spacing: 8) {
          Text(Measure.percent(load))
            .font(.panelFigure)
            .monospacedDigit()

          ActivityTrendChart(trend: trend)
        }

        ActivityDetails(details: details)
      }
    }
    .frame(maxWidth: .infinity)
  }
}
