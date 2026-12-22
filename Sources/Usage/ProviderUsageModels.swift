import KoogoCore
import PanelUI
import SwiftUI

struct ProviderUsageModels: View {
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
