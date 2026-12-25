import SwiftUI

package struct DotMatrixChart: View {
  package init(values: [Double], highlightedColumn: Int? = nil) {
    self.values = values
    self.highlightedColumn = highlightedColumn
  }

  package static let height: CGFloat = 44
  package static let rows = 5

  package var body: some View {
    dots(values)
      .fill(.panelLabel)
      .background {
        dots(values.map { _ in 1 })
          .fill(.panelLabel.opacity(0.08))

        if let highlightedColumn {
          dots(values.indices.map { $0 == highlightedColumn ? 1 : 0 })
            .fill(.panelLabel.opacity(0.24))
        }
      }
      .frame(height: Self.height * panelScale)
      .accessibilityHidden(true)
  }

  package static func columns(fitting width: CGFloat) -> Int {
    Int((width + DotMatrix.gap) / 9)
  }

  @Environment(\.displayScale) private var displayScale
  @Environment(\.panelScale) private var panelScale

  private let values: [Double]
  private let highlightedColumn: Int?

  private func dots(_ values: [Double]) -> DotMatrix {
    DotMatrix(values: values, displayScale: displayScale, panelScale: panelScale)
  }
}

/// swift charts and drawing groups incur large offscreen graphics allocations inside the glass panel.
private struct DotMatrix: Shape {
  static let gap: CGFloat = 2

  var values: [Double]
  let displayScale: CGFloat
  let panelScale: CGFloat

  var animatableData: AnimatableValues {
    get { AnimatableValues(values) }
    set { values = newValue.values }
  }

  func path(in rect: CGRect) -> Path {
    let gap = Self.gap * panelScale
    let slot = CGSize(
      width: (rect.width + gap) / CGFloat(values.count),
      height: (rect.height + gap) / CGFloat(DotMatrixChart.rows),
    )
    guard slot.width.isFinite else { return Path() }
    var path = Path()
    for (column, value) in values.enumerated() {
      let left = pixelSnapped(slot.width * CGFloat(column))
      let right = pixelSnapped(slot.width * CGFloat(column + 1) - gap)
      for row in 0..<Int((value * Double(DotMatrixChart.rows)).rounded(.up)) {
        let bottom = pixelSnapped(slot.height * CGFloat(row))
        let top = pixelSnapped(slot.height * CGFloat(row + 1) - gap)
        path.addRoundedRect(
          in: CGRect(x: rect.minX + left, y: rect.maxY - top, width: right - left, height: top - bottom),
          cornerSize: CGSize(width: 2 * panelScale, height: 2 * panelScale),
        )
      }
    }
    return path
  }

  private func pixelSnapped(_ length: CGFloat) -> CGFloat {
    (length * displayScale).rounded() / displayScale
  }
}
