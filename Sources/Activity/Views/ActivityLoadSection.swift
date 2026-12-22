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
          Text(Measure(fraction: load).text)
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

struct ActivityDetails: View {
  let details: KeyValuePairs<String, String>

  var body: some View {
    HStack(spacing: PanelLayout.columnGap) {
      ForEach(details, id: \.key) { detail in
        VStack(alignment: .leading, spacing: 2) {
          Text(detail.key)
            .foregroundStyle(.secondary)

          Text(detail.value)
            .font(.panelTitle)
            .monospacedDigit()
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .font(.panelCaption)
  }
}
