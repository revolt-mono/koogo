import AppKit
import SwiftUI

package struct PanelProgressViewStyle: ProgressViewStyle {
  package func makeBody(configuration: Configuration) -> some View {
    GeometryReader { geometry in
      let filled = geometry.size.width * (configuration.fractionCompleted ?? 0)
      let grainWidth = min(Self.grainSize.width * panelScale, 2 * filled, 2 * (geometry.size.width - filled))

      HStack(spacing: 0) {
        Color.panelLabel
          .frame(width: filled - grainWidth / 2)

        Self.grain
          .resizable()
          .frame(width: grainWidth)
      }
    }
    .frame(height: Self.grainSize.height * panelScale)
    .background(Color.panelLabel.opacity(0.09))
    .clipShape(.rect(cornerRadius: 2 * panelScale))
  }

  private static let grainSize = CGSize(width: 24, height: 6)

  /// swiftui's image renderer allocates large gpu scratch buffers.
  private static let grain = Image(
    nsImage: NSImage(size: grainSize, flipped: true) { bounds in
      // grains straddle device pixels at fractional panel scales, where blended edges show as a grid.
      NSGraphicsContext.current?.shouldAntialias = false
      for column in 0..<Int(bounds.width) {
        let progress = (Double(column) + 0.5) / bounds.width
        for row in 0..<Int(bounds.height) {
          let wave = sin(Double(column) * 127.1 + Double(row) * 311.7) * 43_758.5453
          let noise = wave - wave.rounded(.down)
          let opacity = 1.2 - 1.3 * progress - 0.45 * noise * min(1, 3 * progress)
          NSColor(.panelLabel.opacity(min(max(opacity, 0), 1))).setFill()
          CGRect(x: column, y: row, width: 1, height: 1).fill(using: .copy)
        }
      }
      return true
    }
  )

  @Environment(\.panelScale) private var panelScale
}

extension ProgressViewStyle where Self == PanelProgressViewStyle {
  package static var panel: PanelProgressViewStyle {
    PanelProgressViewStyle()
  }
}
