import SwiftUI

extension EnvironmentValues {
  @Entry package var panelScale: CGFloat = 1
}

extension CGFloat {
  package func pixelSnapped(at displayScale: CGFloat) -> CGFloat {
    (self * displayScale).rounded() / displayScale
  }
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
