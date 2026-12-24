import KoogoCore
import PanelUI
import SwiftUI

package struct ProviderUsageCard<Accessory: View>: View {
  package init(provider: Provider, usage: ProviderUsageSnapshot, plan: String?, @ContentBuilder accessory: () -> Accessory) {
    self.provider = provider
    self.usage = usage
    self.plan = plan
    self.accessory = accessory()
  }

  package var body: some View {
    PanelSection {
      PanelHeading(provider.title, image: provider.symbol, detail: plan)
        .accessibilityLabel(plan.map { "\(provider.title), \($0) plan" } ?? provider.title)
    } content: {
      VStack(spacing: 12 * panelScale) {
        accessory

        DailyUsageChart(days: usage.dailyLast30Days, hoveredIndex: $hoveredIndex)

        HStack(spacing: PanelLayout.columnGap * panelScale) {
          ForEach(UsagePeriod.allCases, id: \.self) { period in
            ProviderUsagePeriodColumn(provider: provider, period: period, usage: usage.periods[period])
          }
        }
        .opacity(hoveredIndex == nil ? 1 : 0)
        .overlay {
          if let hoveredIndex {
            let day = usage.dailyLast30Days[hoveredIndex]
            UsageColumn(title: day.date.formatted(.displayDay), usage: day.usage)
          }
        }
      }
    }
  }

  @Environment(\.panelScale) private var panelScale
  @State private var hoveredIndex: Int?

  private let provider: Provider
  private let usage: ProviderUsageSnapshot
  private let plan: String?
  private let accessory: Accessory
}

private struct ProviderUsagePeriodColumn: View {
  let provider: Provider
  let period: UsagePeriod
  let usage: ProviderUsagePeriodSnapshot

  var body: some View {
    PanelDisclosure { isPresented in
      UsageColumn(title: period.title, usage: usage.total)
        .panelHighlight(isPresented || isHovered)
        .onPointerHover { isHovered = $0 }
    } content: {
      ProviderUsageModels(provider: provider, period: period, usage: usage)
    }
    .accessibilityLabel("\(provider.title) \(period.title) model usage")
    .panelHighlightOutset()
  }

  @State private var isHovered = false
}

private struct UsageColumn: View {
  let title: String
  let usage: UsagePeriodSnapshot

  var body: some View {
    VStack(alignment: .leading, spacing: 2 * panelScale) {
      Text(title)
        .foregroundStyle(.secondary)

      Text(usage.cost.usd.formatted(.usd))
        .scaledFont(.panelTitle)

      Text("\(usage.processedTokens.formatted(.compactTokens)) tokens")
        .foregroundStyle(.secondary)
    }
    .scaledFont(.panelCaption)
    .monospacedDigit()
    .lineLimit(1)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @Environment(\.panelScale) private var panelScale
}
