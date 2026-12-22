import SwiftUI

package struct PanelSection<Header: View, Content: View>: View {
  package init(@ContentBuilder header: () -> Header, @ContentBuilder content: () -> Content) {
    self.header = header()
    self.content = content()
  }

  package var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      header
        .padding(.horizontal, PanelLayout.cardInset)

      content
        .panelCard()
    }
  }

  private let header: Header
  private let content: Content
}

extension PanelSection where Header == PanelHeading {
  package init(_ title: String, systemImage: String, detail: String? = nil, @ContentBuilder content: () -> Content) {
    self.init(
      header: { PanelHeading(title, image: Image(systemName: systemImage), detail: detail) },
      content: content,
    )
  }
}

extension View {
  package func panelCard() -> some View {
    padding(PanelLayout.cardInset)
      .background(.panelCard, in: .rect(cornerRadius: 14))
      .coordinateSpace(.panelCard)
  }
}

extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
  static var panelCard: Self {
    .named("panel-card")
  }
}
