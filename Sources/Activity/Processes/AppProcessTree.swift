import PanelUI
import SwiftUI

struct AppProcessTree: View {
  let members: [AppProcessMember]

  var body: some View {
    Grid(alignment: .trailing, horizontalSpacing: 8 * panelScale, verticalSpacing: 0) {
      ForEach(members.indices, id: \.self) { index in
        let member = members[index]
        GridRow {
          Text(member.name)
            .foregroundStyle(.secondary)
            .padding(.leading, CGFloat(member.depth) * ProcessTreeGuide.indent * panelScale)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: ProcessTreeGuide.rowHeight * panelScale)

          Text(Measure.percent(member.cpu))
            .foregroundStyle(.secondary)
            .fixedSize()

          Text(Measure.bytes(member.footprint))
            .fixedSize()
        }
      }
    }
    .monospacedDigit()
    .background {
      ProcessTreeGuide(depths: members.map(\.depth), displayScale: displayScale, panelScale: panelScale)
        .fill(.tertiary)
        .accessibilityHidden(true)
    }
  }

  @Environment(\.displayScale) private var displayScale
  @Environment(\.panelScale) private var panelScale
}

private struct ProcessTreeGuide: Shape {
  static let indent: CGFloat = 10
  static let rowHeight: CGFloat = 13
  static let lineWidth: CGFloat = 1

  let depths: [Int]
  let displayScale: CGFloat
  let panelScale: CGFloat

  func path(in rect: CGRect) -> Path {
    let lineWidth = snapped(Self.lineWidth)
    var path = Path()
    var latestRows = [Int: Int]()
    for (row, depth) in depths.enumerated() {
      latestRows[depth] = row
      guard let parentRow = latestRows[depth - 1] else { continue }
      let left = snapped(CGFloat(depth - 1) * Self.indent + 4)
      let right = snapped(CGFloat(depth) * Self.indent - 2)
      let top = snapped(CGFloat(parentRow + 1) * Self.rowHeight)
      let middle = snapped((CGFloat(row) + 0.5) * Self.rowHeight - Self.lineWidth / 2)
      path.addRect(CGRect(x: rect.minX + left, y: rect.minY + top, width: lineWidth, height: middle - top))
      path.addRect(CGRect(x: rect.minX + left, y: rect.minY + middle, width: right - left, height: lineWidth))
    }
    return path
  }

  private func snapped(_ length: CGFloat) -> CGFloat {
    (length * panelScale).pixelSnapped(at: displayScale)
  }
}
