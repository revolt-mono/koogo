import SwiftUI

package struct PanelSection<Header: View, Content: View>: View {
  package init(@ContentBuilder header: () -> Header, @ContentBuilder content: () -> Content) {
    self.header = header()
    self.content = content()
  }

  package var body: some View {
    VStack(alignment: .leading, spacing: 6 * panelScale) {
      header
        .padding(.horizontal, PanelLayout.cardInset * panelScale)

      content
        .panelCard()
    }
  }

  @Environment(\.panelScale) private var panelScale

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
    modifier(PanelCard())
  }
}

private struct PanelCard: ViewModifier {
  func body(content: Content) -> some View {
    content
      .padding(PanelLayout.cardInset * panelScale)
      .background(.panelCard, in: .rect(cornerRadius: 14 * panelScale))
      .coordinateSpace(.panelCard)
  }

  @Environment(\.panelScale) private var panelScale
}

extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
  static var panelCard: Self {
    .named("panel-card")
  }
}
