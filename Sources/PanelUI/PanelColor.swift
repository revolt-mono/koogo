import SwiftUI

extension ShapeStyle where Self == Color {
  package static var panelRaised: Color {
    .white.opacity(0.06)
  }

  package static var panelCard: Color {
    .white.opacity(0.045)
  }

  /// the primary swiftui color turns gray under glass vibrancy; a gradient text style drops page slides to 60 hz because the window server redraws every glyph mask each frame.
  package static var panelLabel: Color {
    Color(white: 0xFC / 255)
  }

  package static var panelGreen: Color {
    Color(red: 111 / 255, green: 207 / 255, blue: 124 / 255)
  }

  package static var panelOrange: Color {
    Color(red: 224 / 255, green: 138 / 255, blue: 79 / 255)
  }
}
