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

        DailyUsageChart(days: usage.dailyLast30Days, hover: $hover)

        HStack(spacing: PanelLayout.columnGap * panelScale) {
          ForEach(UsagePeriod.allCases, id: \.self) { period in
            ProviderUsagePeriodColumn(provider: provider, period: period, usage: usage.periods[period])
          }
        }
        .opacity(hover.presentedDay == nil ? 1 : 0)
        .overlay(alignment: .leadingFirstTextBaseline) {
          if let day = hover.presentedDay {
            DailyUsageDetail(day: usage.dailyLast30Days[day])
          }
        }
        .motionAnimation(.easeOut(duration: 0.12), value: hover.presentedDay == nil)
      }
    }
  }

  @Environment(\.panelScale) private var panelScale
  @State private var hover = DailyUsageHover.outside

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
