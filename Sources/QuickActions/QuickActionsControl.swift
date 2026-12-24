import PanelUI
import SwiftUI

package struct QuickActionsControl: View {
  package init() { }

  package var body: some View {
    PanelDisclosure { isPresented in
      Image(systemName: "square.grid.2x2")
        .scaledFont(.system(size: 11))
        .frame(width: 28 * panelScale, height: 24 * panelScale)
        .foregroundStyle(isPresented ? .primary : .secondary)
    } content: {
      QuickActionsPopoverContent(models: models)
    }
    .accessibilityLabel("Quick Actions")
  }

  @Environment(\.panelScale) private var panelScale
  @State private var models = QuickActionModels()
}
