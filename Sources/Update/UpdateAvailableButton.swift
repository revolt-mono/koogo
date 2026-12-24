import PanelUI
import SwiftUI

package struct UpdateAvailableButton: View {
  package init() { }

  package var body: some View {
    Button(action: updateModel.checkForUpdates) {
      Text("Update")
        .scaledFont(.panelCaption.weight(.semibold))
        .panelToolbarCapsule(tint: .accentColor)
    }
    .buttonStyle(.panel)
    .accessibilityLabel("Update available")
    .transition(.move(edge: .top).combined(with: .opacity))
  }

  @Environment(UpdateModel.self) private var updateModel
}
