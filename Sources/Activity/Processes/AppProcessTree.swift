import SwiftUI

struct AppProcessTree: View {
  let members: [AppProcessMember]

  var body: some View {
    Grid(alignment: .trailing, horizontalSpacing: 8 * panelScale, verticalSpacing: 2 * panelScale) {
      ForEach(members.indices, id: \.self) { index in
        let member = members[index]
        GridRow {
          HStack(spacing: 0) {
            Text(guide(at: index))
              .monospaced()
              .foregroundStyle(.tertiary)
              .layoutPriority(1)
              .accessibilityHidden(true)

            Text(member.name)
              .foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .frame(height: Self.rowHeight * panelScale)

          Text(Measure.percent(member.cpu))
            .foregroundStyle(.secondary)
            .fixedSize()

          Text(Measure.bytes(member.footprint))
            .fixedSize()
        }
      }
    }
    .monospacedDigit()
  }

  private static let rowHeight: CGFloat = 11

  @Environment(\.panelScale) private var panelScale

  private func guide(at index: Int) -> String {
    let depth = members[index].depth
    guard depth > 0 else { return "" }
    func hasLaterSibling(_ level: Int) -> Bool {
      members[(index + 1)...].first { $0.depth <= level }?.depth == level
    }
    let lines = (1..<depth).map { hasLaterSibling($0) ? "│ " : "  " }.joined()
    return lines + (hasLaterSibling(depth) ? "├ " : "└ ")
  }
}
