import SwiftUI

package struct PanelMeterLabel: View {
  package init(_ title: String, value: String) {
    self.title = title
    self.value = value
  }

  package var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 4 * panelScale) {
      Text(title)
        .scaledFont(.panelCaption)
        .foregroundStyle(.secondary)
        .minimumScaleFactor(0.8)

      Spacer(minLength: 0)

      RollingText(text: value)
        .scaledFont(.panelTitle)
        .monospacedDigit()
        .layoutPriority(1)
    }
    .lineLimit(1)
    .frame(height: 14 * panelScale)
  }

  @Environment(\.panelScale) private var panelScale

  private let title: String
  private let value: String
}
