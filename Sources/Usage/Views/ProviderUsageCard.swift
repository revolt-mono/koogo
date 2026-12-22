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
      VStack(spacing: 12) {
        accessory

        DailyUsageChart(days: usage.dailyLast30Days, hoveredIndex: $hoveredIndex)

        HStack(spacing: PanelLayout.columnGap) {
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
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
        .foregroundStyle(.secondary)

      Text(usage.cost.usd.formatted(.usd))
        .font(.panelTitle)

      Text("\(usage.processedTokens.formatted(.compactTokens)) tokens")
        .foregroundStyle(.secondary)
    }
    .font(.panelCaption)
    .monospacedDigit()
    .lineLimit(1)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct ProviderUsageModels: View {
  let provider: Provider
  let period: UsagePeriod
  let usage: ProviderUsagePeriodSnapshot

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 6) {
        PanelPopoverHeader(provider.title, image: provider.symbol) {
          Text(period.title)
            .font(.panelCaption)
        }

        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(usage.total.cost.usd.formatted(.usd))
            .font(.panelFigure)

          Text("\(usage.total.processedTokens.formatted(.compactTokens)) tokens")
            .font(.panelDetail)
            .foregroundStyle(.secondary)
        }
      }

      if usage.models.isEmpty {
        Text("No usage during this period")
          .foregroundStyle(.secondary)
      } else {
        let rowSpacing: CGFloat = 10
        let contentHeight = CGFloat(usage.models.count) * (ModelUsageRow.height + rowSpacing) - rowSpacing

        ScrollView {
          VStack(spacing: rowSpacing) {
            ForEach(usage.models) { model in
              ModelUsageRow(
                model: model,
                detail: model.detail(billedBy: provider),
                share: model.usage.cost.share(of: usage.total.cost),
              )
            }
          }
        }
        .panelScroll(scrollerInset: PanelLayout.popoverInset)
        .padding(.trailing, -PanelLayout.popoverInset)
        .frame(height: min(contentHeight, 232))
      }
    }
    .monospacedDigit()
  }
}

private struct ModelUsageRow: View {
  static let height: CGFloat = 33

  let model: ModelUsageSnapshot
  let detail: String
  let share: Decimal

  var body: some View {
    VStack(spacing: 4) {
      VStack(spacing: 2) {
        HStack(spacing: 12) {
          Text(model.modelName)
            .tooltip(model.modelName)

          Spacer(minLength: 0)

          Text(model.usage.cost.usd.formatted(.usd))
            .layoutPriority(1)
        }
        .font(.panelTitle)
        .frame(height: 14)

        HStack(spacing: 12) {
          Text(detail)

          Spacer(minLength: 0)

          Text(share.formatted(.usagePercent))
            .layoutPriority(1)
        }
        .foregroundStyle(.secondary)
        .frame(height: 11)
      }
      .lineLimit(1)

      Color.panelLabel
        .scaleEffect(x: NSDecimalNumber(decimal: share).doubleValue, anchor: .leading)
        .background(Color.panelLabel.opacity(0.1))
        .clipShape(.capsule)
        .frame(height: 2)
        .accessibilityHidden(true)
    }
  }
}

extension Provider {
  fileprivate var symbol: Image {
    switch self {
    case .codex: Image("OpenAISymbol", bundle: .module)
    case .claude: Image("ClaudeSymbol", bundle: .module)
    case .piAgent: Image("PiSymbol", bundle: .module)
    }
  }
}

extension ModelUsageSnapshot {
  fileprivate func detail(billedBy provider: Provider) -> String {
    let tokens = "\(usage.processedTokens.formatted(.compactTokens)) tokens"
    guard provider == .piAgent, let route = id?.rawValue.split(separator: "/").first else { return tokens }
    return "\(route) · \(tokens)"
  }
}

extension Picodollars {
  fileprivate func share(of total: Self) -> Decimal {
    total == .zero ? 0 : usd / total.usd
  }
}
