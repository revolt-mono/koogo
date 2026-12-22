import PanelUI
import SwiftUI

package struct UpdateAvailableButton: View {
  package init() { }

  package var body: some View {
    Button(action: updateModel.checkForUpdates) {
      Text("Update")
        .font(.panelCaption.weight(.semibold))
        .padding(.horizontal, PanelLayout.cardInset)
        .frame(height: 24)
        .contentShape(.capsule)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Update available")
    .transition(.move(edge: .top).combined(with: .opacity))
  }

  @Environment(UpdateModel.self) private var updateModel
}
