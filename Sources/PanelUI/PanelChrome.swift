import SwiftUI

package enum PanelLayout {
  package static let inset: CGFloat = 20
  package static let gap: CGFloat = 12
  package static let pageScrollMargins = EdgeInsets(top: gap, leading: inset, bottom: pageIndicatorInset, trailing: inset)

  private static let pageIndicatorInset: CGFloat = 32
}

package struct PanelSection<Header: View, Content: View>: View {
  package init(@ContentBuilder header: () -> Header, @ContentBuilder content: () -> Content) {
    self.header = header()
    self.content = content()
  }

  package var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      header
        .padding(.horizontal, 6)

      content
        .panelCard()
    }
  }

  private let header: Header
  private let content: Content
}

extension PanelSection where Header == PanelSectionTitle {
  package init(_ title: String, subtitle: String? = nil, @ContentBuilder content: () -> Content) {
    self.init(header: { PanelSectionTitle(title: title, subtitle: subtitle) }, content: content)
  }
}

extension View {
  package func panelCard() -> some View {
    padding(12).background(.panelCard, in: .rect(cornerRadius: 8))
  }
}

package struct PanelSectionTitle: View {
  package init(title: String, subtitle: String? = nil) {
    self.title = title
    self.subtitle = subtitle
  }

  package var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(title)

      if let subtitle {
        Spacer(minLength: 0)

        Text(subtitle)
          .lineLimit(1)
      }
    }
    .font(.system(size: 10, weight: .semibold))
    .foregroundStyle(.secondary)
  }

  private let title: String
  private let subtitle: String?
}

package struct PanelProgressViewStyle: ProgressViewStyle {
  package func makeBody(configuration: Configuration) -> some View {
    Color.panelLabel
      .scaleEffect(x: configuration.fractionCompleted ?? 0, anchor: .leading)
      .frame(height: 5)
      .background(Color.panelLabel.opacity(0.10))
      .clipShape(.capsule)
  }
}

extension ProgressViewStyle where Self == PanelProgressViewStyle {
  package static var panel: PanelProgressViewStyle {
    PanelProgressViewStyle()
  }
}

extension ShapeStyle where Self == Color {
  package static var panelRaised: Color {
    .white.opacity(0.06)
  }

  package static var panelCard: Color {
    .white.opacity(0.024)
  }

  /// the primary swiftui color turns gray under glass vibrancy; a gradient text style drops page slides to 60 hz because the window server redraws every glyph mask each frame.
  package static var panelLabel: Color {
    Color(white: 0xFC / 255)
  }

  package static var panelGreen: Color {
    Color(red: 0, green: 128 / 255, blue: 9 / 255).opacity(0.6)
  }
}
