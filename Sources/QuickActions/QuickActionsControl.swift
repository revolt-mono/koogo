import PanelUI
import SwiftUI

package struct QuickActionsControl: View {
  package init() { }

  package var body: some View {
    PanelDisclosure { isPresented in
      Image(systemName: "square.grid.2x2")
        .font(.system(size: 11))
        .frame(width: 28, height: 24)
        .foregroundStyle(isPresented ? .primary : .secondary)
    } content: {
      QuickActionsPopoverContent(models: models)
    }
    .accessibilityLabel("Quick Actions")
  }

  @State private var models = QuickActionModels()
}
