import PanelUI
import SwiftUI

package struct InboxPage: View {
  package init() { }

  package var body: some View {
    VStack(spacing: PanelLayout.sectionGap - PanelLayout.pageScrollMargins.top) {
      TodoComposer()
        .padding(.horizontal, PanelLayout.inset)
        .padding(.top, PanelLayout.gap)

      TodoList()
    }
    .frame(maxHeight: .infinity, alignment: .top)
  }
}
