import PanelUI
import SwiftUI

struct ActivityMeterSection: View {
  let title: String
  let systemImage: String
  let summary: String
  let label: String
  let value: String
  let share: Double
  let details: KeyValuePairs<String, String>

  var body: some View {
    PanelSection(title, systemImage: systemImage, detail: summary) {
      VStack(spacing: 12 * panelScale) {
        VStack(spacing: 4 * panelScale) {
          PanelMeterLabel(label, value: value)

          ProgressView(value: share)
            .progressViewStyle(.panel)
            .accessibilityLabel("\(title) \(label.lowercased())")
            .accessibilityValue(Measure.percent(share))
        }

        ActivityDetails(details: details)
      }
    }
  }

  @Environment(\.panelScale) private var panelScale
}
