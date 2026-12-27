import PanelUI
import SwiftUI

package struct UsageSummaryView: View {
  package init(summary: UsageSummarySnapshot) {
    self.summary = summary
  }

  package var body: some View {
    VStack(alignment: .leading, spacing: 8 * panelScale) {
      UsageSummaryPeriod(title: UsagePeriod.today.title, usage: summary.today, font: .panelDisplay)
      UsageSummaryPeriod(title: UsagePeriod.last7Days.title, usage: summary.last7Days, font: .panelFigure)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @Environment(\.panelScale) private var panelScale

  private let summary: UsageSummarySnapshot
}

private struct UsageSummaryPeriod: View {
  let title: String
  let usage: UsageSummaryPeriodSnapshot
  let font: Font

  var body: some View {
    VStack(alignment: .leading, spacing: 2 * panelScale) {
      HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
        Text(title)
          .foregroundStyle(.secondary)

        UsageCostTrend(change: usage.costChange)
      }

      ViewThatFits(in: .horizontal) {
        amount(font: font)
        amount(font: .panelFigure)
      }
    }
    .scaledFont(.panelCaption)
    .lineLimit(1)
    .monospacedDigit()
  }

  @Environment(\.panelScale) private var panelScale

  private func amount(font: Font) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
      AnimatedNumericText(text: usage.current.cost.usd.formatted(.usd))
        .scaledFont(font)

      AnimatedNumericText(text: "\(usage.current.processedTokens.formatted(.compactTokens)) tokens")
        .scaledFont(.panelDetail)
        .foregroundStyle(.secondary)
    }
    .fixedSize()
  }
}

private struct UsageCostTrend: View {
  let change: UsageCostChange

  var body: some View {
    let (arrow, fraction, color): (String, Decimal, Color) =
      switch change {
      case .increase(let fraction):
        ("↑ ", fraction, .panelGreen)
      case .decrease(let fraction):
        ("↓ ", fraction, .panelOrange)
      case .unchanged:
        ("", 0, .secondary)
      }
    let percentage = fraction.formatted(.usagePercent)

    AnimatedNumericText(text: arrow + percentage)
      .foregroundStyle(color)
      .accessibilityRepresentation {
        switch change {
        case .increase:
          Text("Cost increased \(percentage) from the previous period")
        case .decrease:
          Text("Cost decreased \(percentage) from the previous period")
        case .unchanged:
          Text("Cost unchanged from the previous period")
        }
      }
  }
}

private struct AnimatedNumericText: View {
  let text: String

  var body: some View {
    // swiftui keeps updating unselected fit candidates, preventing their animations from settling.
    RollingText(text: text)
      .motionAnimation(isOnScreen ? .smooth(duration: 0.35) : nil, value: text)
      .onAppear { isOnScreen = true }
      .onDisappear { isOnScreen = false }
  }

  @State private var isOnScreen = false
}
