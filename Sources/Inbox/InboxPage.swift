import PanelUI
import SwiftUI

package struct InboxPage: View {
  package init() { }

  package var body: some View {
    VStack(spacing: (PanelLayout.sectionGap - PanelLayout.pageScrollMargins.top) * panelScale) {
      TodoComposer()
        .padding(.horizontal, PanelLayout.inset * panelScale)
        .padding(.top, PanelLayout.gap * panelScale)

      TodoList()
    }
    .frame(maxHeight: .infinity, alignment: .top)
  }

  @Environment(\.panelScale) private var panelScale
}
