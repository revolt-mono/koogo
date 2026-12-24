import PanelUI
import SwiftUI

struct ActivityDetails: View {
  let details: KeyValuePairs<String, String>

  var body: some View {
    HStack(spacing: PanelLayout.columnGap * panelScale) {
      ForEach(details, id: \.key) { detail in
        VStack(alignment: .leading, spacing: 2 * panelScale) {
          Text(detail.key)
            .foregroundStyle(.secondary)

          Text(detail.value)
            .scaledFont(.panelTitle)
            .monospacedDigit()
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .scaledFont(.panelCaption)
  }

  @Environment(\.panelScale) private var panelScale
}
