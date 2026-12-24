import SwiftUI

extension EnvironmentValues {
  /// swiftui's scale effect stretches text drawn at its original size, so views multiply their own lengths.
  @Entry package var panelScale: CGFloat = 1
}

extension View {
  package func scaledFont(_ font: Font) -> some View {
    modifier(ScaledFont(font: font))
  }
}

private struct ScaledFont: ViewModifier {
  let font: Font

  func body(content: Content) -> some View {
    content.font(font.scaled(by: panelScale))
  }

  @Environment(\.panelScale) private var panelScale
}
