import PanelUI
import SwiftUI

package struct DisplayBoostIndicator: View {
  package init() { }

  package var body: some View {
    HStack(spacing: 4 * panelScale) {
      Image(systemName: "flame.fill")

      Text("GPU UPUP")
    }
    .scaledFont(.panelCaption)
    .foregroundStyle(.panelOrange)
    .panelToolbarCapsule(isInteractive: false)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Juicy GPU running")
    .tooltip("Keeping the GPU active for your external display.")
    .transition(.move(edge: .top).combined(with: .opacity))
  }

  @Environment(\.panelScale) private var panelScale
}
