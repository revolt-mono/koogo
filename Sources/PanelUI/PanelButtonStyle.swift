import SwiftUI

package struct PanelButtonStyle: ButtonStyle {
  package func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .opacity(isEnabled ? 1 : 0.5)
  }

  @Environment(\.isEnabled) private var isEnabled
}

extension ButtonStyle where Self == PanelButtonStyle {
  package static var panel: PanelButtonStyle {
    PanelButtonStyle()
  }
}
