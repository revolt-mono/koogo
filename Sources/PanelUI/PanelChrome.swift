import SwiftUI

package enum PanelLayout {
  package static let width: CGFloat = 320
  package static let inset: CGFloat = 12
  package static let cardInset: CGFloat = 12
  package static let popoverInset: CGFloat = 16
  package static let columnGap: CGFloat = 14
  package static let gap: CGFloat = 12
  package static let sectionGap: CGFloat = 14
  package static let pageScrollMargins = EdgeInsets(top: gap, leading: inset, bottom: pageIndicatorInset, trailing: inset)

  private static let pageIndicatorInset: CGFloat = 28
}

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

extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
  package static var panelPage: Self {
    .named("panel-page")
  }
}

extension View {
  package func panelCard() -> some View {
    padding(PanelLayout.cardInset).background(.panelCard, in: .rect(cornerRadius: 14))
  }
}

extension ShapeStyle where Self == Color {
  package static var panelRaised: Color {
    .white.opacity(0.06)
  }

  package static var panelCard: Color {
    .white.opacity(0.045)
  }

  /// the primary swiftui color turns gray under glass vibrancy; a gradient text style drops page slides to 60 hz because the window server redraws every glyph mask each frame.
  package static var panelLabel: Color {
    Color(white: 0xFC / 255)
  }

  package static var panelGreen: Color {
    Color(red: 111 / 255, green: 207 / 255, blue: 124 / 255)
  }

  package static var panelOrange: Color {
    Color(red: 224 / 255, green: 138 / 255, blue: 79 / 255)
  }
}
