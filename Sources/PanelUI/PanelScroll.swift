import SwiftUI

extension View {
  package func panelPageScroll() -> some View {
    modifier(PanelPageScroll())
  }

  package func panelScroll(scrollerInset: CGFloat) -> some View {
    contentMargins(.trailing, scrollerInset, for: .scrollContent)
      .modifier(ScrollEdgeFade(scrollerInset: scrollerInset))
  }
}

private struct PanelPageScroll: ViewModifier {
  func body(content: Content) -> some View {
    let margins = PanelLayout.pageScrollMargins

    content
      .contentMargins(.top, margins.top * panelScale, for: .scrollContent)
      .contentMargins(.leading, margins.leading * panelScale, for: .scrollContent)
      .contentMargins(.bottom, margins.bottom * panelScale, for: .scrollContent)
      .panelScroll(scrollerInset: margins.trailing * panelScale)
  }

  @Environment(\.panelScale) private var panelScale
}

private struct ScrollEdgeFade: ViewModifier {
  let scrollerInset: CGFloat

  func body(content: Content) -> some View {
    let fadeDepth = Self.fadeDepth * panelScale

    content
      .scrollBounceBehavior(.basedOnSize)
      .onScrollGeometryChange(for: EdgeDepths.self) { geometry in
        let above = geometry.contentInsets.top + geometry.visibleRect.minY
        let below = geometry.contentSize.height + geometry.contentInsets.bottom - geometry.visibleRect.maxY
        return EdgeDepths(top: Self.depth(hiding: above, upTo: fadeDepth), bottom: Self.depth(hiding: below, upTo: fadeDepth))
      } action: { _, newDepths in
        depths = newDepths
      }
      .mask {
        HStack(spacing: 0) {
          VStack(spacing: 0) {
            LinearGradient(gradient: Self.ramp, startPoint: .top, endPoint: .bottom)
              .frame(height: depths.top)
            Rectangle()
            LinearGradient(gradient: Self.ramp, startPoint: .bottom, endPoint: .top)
              .frame(height: depths.bottom)
          }
          Rectangle()
            .frame(width: scrollerInset)
        }
      }
  }

  private static let fadeDepth: CGFloat = 64
  private static let ramp = Gradient(
    stops: [
      (0, 0),
      (0.15, 0.05),
      (0.3, 0.18),
      (0.45, 0.38),
      (0.6, 0.62),
      (0.75, 0.83),
      (0.87, 0.95),
      (0.95, 0.99),
      (1, 1),
    ]
    .map { location, opacity in .init(color: .black.opacity(opacity), location: location) }
  )

  @Environment(\.panelScale) private var panelScale
  @State private var depths = EdgeDepths()

  private static func depth(hiding distance: CGFloat, upTo limit: CGFloat) -> CGFloat {
    min((max(distance, 0) * limit).squareRoot(), limit)
  }
}

private struct EdgeDepths: Equatable {
  var top: CGFloat = 0
  var bottom: CGFloat = 0
}
