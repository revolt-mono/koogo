import PanelUI
import SwiftUI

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
