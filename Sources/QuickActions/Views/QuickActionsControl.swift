import PanelUI
import SwiftUI

package struct QuickActionsControl: View {
  package init() { }

  package var body: some View {
    PanelDisclosure(arrowEdge: .bottom) { isPresented in
      Image(systemName: "bolt.fill")
        .font(.system(size: 10))
        .frame(width: 28, height: 24)
        .foregroundStyle(isPresented ? .primary : .secondary)
    } content: {
      QuickActionsPopoverContent(models: models)
    }
    .accessibilityLabel("Quick Actions")
  }

  @State private var models = QuickActionModels()
}
