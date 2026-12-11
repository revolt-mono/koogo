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
      ProviderUsageHeader(provider: provider, plan: plan)
    } content: {
      VStack(spacing: 12) {
        accessory

        DailyUsageChart(days: usage.dailyLast30Days)

        VStack(spacing: 6) {
          ForEach(UsagePeriod.allCases, id: \.self) { period in
            ProviderUsagePeriodRow(
              provider: provider,
              period: period,
              usage: usage.periods[period],
            )
          }
        }
        .font(.system(size: 9, weight: .medium))
      }
    }
  }

  private let provider: Provider
  private let usage: ProviderUsageSnapshot
  private let plan: String?
  private let accessory: Accessory
}

private struct ProviderUsagePeriodRow: View {
  let provider: Provider
  let period: UsagePeriod
  let usage: ProviderUsagePeriodSnapshot

  var body: some View {
    PanelDisclosure { _ in
      HStack(spacing: 4) {
        ProviderUsageRow(title: period.title, usage: usage.total)

        Image(systemName: "chevron.right")
          .foregroundStyle(.secondary)
      }
    } content: {
      ProviderUsageModelsView(title: period.title, models: usage.models)
    }
    .accessibilityLabel("\(provider.title) \(period.title) model usage")
  }
}

private struct ProviderUsageModelsView: View {
  let title: String
  let models: [ModelUsageSnapshot]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title)
        .fontWeight(.semibold)

      if models.isEmpty {
        Text("No usage during this period")
          .foregroundStyle(.secondary)
      } else {
        let rowHeight: CGFloat = 16
        let rowSpacing: CGFloat = 8
        let contentHeight = CGFloat(models.count) * (rowHeight + rowSpacing) - rowSpacing
        let visibleHeight = min(contentHeight, 256)
        let scrolls = contentHeight > visibleHeight

        ScrollView {
          VStack(spacing: rowSpacing) {
            ForEach(models) { model in
              ProviderUsageRow(title: model.modelName, usage: model.usage)
                .tooltip(model.modelName)
                .frame(height: rowHeight)
            }
          }
        }
        .panelScroll(scrollerInset: scrolls ? 16 : 0)
        .frame(height: visibleHeight)
      }
    }
  }
}

private struct ProviderUsageHeader: View {
  let provider: Provider
  let plan: String?

  var body: some View {
    HStack(spacing: 4) {
      Image(provider.symbolAsset, bundle: .module)
        .resizable()
        .renderingMode(.template)
        .scaledToFit()
        .foregroundStyle(.secondary)
        .frame(width: 12, height: 12)
        .accessibilityHidden(true)

      Text(provider.title)
        .font(.system(size: 11, weight: .semibold))

      if let plan {
        Spacer(minLength: 12)

        Text(plan)
          .font(.system(size: 9, weight: .medium))
          .foregroundStyle(.secondary)
          .lineLimit(1)
          .accessibilityLabel("\(plan) plan")
      }
    }
  }
}

private struct ProviderUsageRow: View {
  let title: String
  let usage: UsagePeriodSnapshot

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(title)
        .fontWeight(.semibold)
        .lineLimit(1)

      Spacer(minLength: 12)

      HStack(spacing: 4) {
        Text("\(usage.processedTokens.formatted(.compactTokens)) tokens ·")
          .foregroundStyle(.secondary)

        Text(usage.cost.usd.formatted(.usd))
          .foregroundStyle(.primary)
      }
      .lineLimit(1)
      .fixedSize(horizontal: true, vertical: false)
    }
    .frame(maxWidth: .infinity)
  }
}

extension Provider {
  fileprivate var symbolAsset: String {
    switch self {
    case .codex: "OpenAISymbol"
    case .claude: "ClaudeSymbol"
    case .piAgent: "PiSymbol"
    }
  }
}
