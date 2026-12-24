import SwiftUI

package struct PanelHeading: View {
  package init(_ title: String, image: Image, detail: String? = nil) {
    self.title = title
    self.image = image
    self.detail = detail
  }

  package var body: some View {
    HStack(spacing: 6 * panelScale) {
      PanelHeadingIcon(image: image)

      Text(title)
        .scaledFont(.panelTitle)
        .layoutPriority(1)

      Spacer(minLength: 0)

      if let detail {
        Text(detail)
          .scaledFont(.panelCaption)
          .foregroundStyle(.secondary)
      }
    }
    .lineLimit(1)
    .frame(height: 14 * panelScale)
    .accessibilityElement(children: .combine)
  }

  @Environment(\.panelScale) private var panelScale

  private let title: String
  private let image: Image
  private let detail: String?
}

package struct PanelPopoverHeader<Trailing: View>: View {
  package init(_ title: String, image: Image? = nil, @ContentBuilder trailing: () -> Trailing = { EmptyView() }) {
    self.title = title
    self.image = image
    self.trailing = trailing()
  }

  package var body: some View {
    HStack(spacing: 6 * panelScale) {
      if let image {
        PanelHeadingIcon(image: image)
      }

      Text(title)

      Spacer(minLength: 0)

      trailing
    }
    .scaledFont(.panelCaption.weight(.semibold))
    .foregroundStyle(.secondary)
    .lineLimit(1)
    .frame(height: 12 * panelScale)
  }

  @Environment(\.panelScale) private var panelScale

  private let title: String
  private let image: Image?
  private let trailing: Trailing
}

private struct PanelHeadingIcon: View {
  let image: Image

  var body: some View {
    image
      .resizable()
      .renderingMode(.template)
      .scaledToFit()
      .foregroundStyle(.secondary)
      .frame(width: 10 * panelScale, height: 10 * panelScale)
      .accessibilityHidden(true)
  }

  @Environment(\.panelScale) private var panelScale
}
