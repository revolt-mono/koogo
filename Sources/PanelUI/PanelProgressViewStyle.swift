import SwiftUI

package struct PanelProgressViewStyle: ProgressViewStyle {
  package func makeBody(configuration: Configuration) -> some View {
    GeometryReader { geometry in
      let filled = geometry.size.width * (configuration.fractionCompleted ?? 0)
      let grainWidth = min(Self.grainSize.width, 2 * filled, 2 * (geometry.size.width - filled))

      HStack(spacing: 0) {
        Color.panelLabel
          .frame(width: filled - grainWidth / 2)

        Self.grain
          .resizable()
          .frame(width: grainWidth)
      }
    }
    .frame(height: Self.grainSize.height)
    .background(Color.panelLabel.opacity(0.09))
    .clipShape(.rect(cornerRadius: 2))
  }

  private static let grainSize = CGSize(width: 24, height: 6)

  private static let grain = Image(size: grainSize) { context in
    for column in 0..<Int(grainSize.width) {
      let progress = (Double(column) + 0.5) / grainSize.width
      for row in 0..<Int(grainSize.height) {
        let wave = sin(Double(column) * 127.1 + Double(row) * 311.7) * 43_758.5453
        let noise = wave - wave.rounded(.down)
        let opacity = 1.2 - 1.3 * progress - 0.45 * noise * min(1, 3 * progress)
        context.fill(
          Path(CGRect(x: column, y: row, width: 1, height: 1)),
          with: .color(.panelLabel.opacity(min(max(opacity, 0), 1))),
        )
      }
    }
  }
}

extension ProgressViewStyle where Self == PanelProgressViewStyle {
  package static var panel: PanelProgressViewStyle {
    PanelProgressViewStyle()
  }
}
