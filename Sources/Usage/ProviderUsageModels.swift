import KoogoCore
import PanelUI
import SwiftUI

struct ProviderUsageModels: View {
  let provider: Provider
  let period: UsagePeriod
  let usage: ProviderUsagePeriodSnapshot

  var body: some View {
    VStack(alignment: .leading, spacing: 12 * panelScale) {
      VStack(alignment: .leading, spacing: 6 * panelScale) {
        PanelPopoverHeader(provider.title, image: provider.symbol) {
          Text(period.title)
            .scaledFont(.panelCaption)
        }

        HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
          Text(usage.total.cost.usd.formatted(.usd))
            .scaledFont(.panelFigure)

          Text("\(usage.total.processedTokens.formatted(.compactTokens)) tokens")
            .scaledFont(.panelDetail)
            .foregroundStyle(.secondary)
        }
      }

      if usage.models.isEmpty {
        Text("No usage during this period")
          .foregroundStyle(.secondary)
      } else {
        ScrollView {
          VStack(spacing: 10 * panelScale) {
            ForEach(usage.models) { model in
              ModelUsageRow(
                model: model,
                share: model.usage.cost.share(of: usage.total.cost),
              )
            }
          }
        }
        .panelScroll(scrollerInset: PanelLayout.popoverInset * panelScale)
        .padding(.trailing, -PanelLayout.popoverInset * panelScale)
        .frame(maxHeight: 232 * panelScale)
      }
    }
    .monospacedDigit()
  }

  @Environment(\.panelScale) private var panelScale
}

private struct ModelUsageRow: View {
  let model: ModelUsageSnapshot
  let share: Decimal

  var body: some View {
    VStack(spacing: 4 * panelScale) {
      VStack(spacing: 2 * panelScale) {
        HStack(spacing: 12 * panelScale) {
          Text(model.modelName)
            .tooltip(model.modelName)

          Spacer(minLength: 0)

          Text(model.usage.cost.usd.formatted(.usd))
            .layoutPriority(1)
        }
        .scaledFont(.panelTitle)
        .frame(height: 14 * panelScale)

        HStack(spacing: 12 * panelScale) {
          Text(model.detail)

          Spacer(minLength: 0)

          Text(share.formatted(.usagePercent))
            .layoutPriority(1)
        }
        .foregroundStyle(.secondary)
        .frame(height: 11 * panelScale)
      }
      .lineLimit(1)

      UsageShareBar(share: share)
    }
  }

  @Environment(\.panelScale) private var panelScale
}

extension ModelUsageSnapshot {
  fileprivate var detail: String {
    let tokens = "\(usage.processedTokens.formatted(.compactTokens)) tokens"
    return if case .routed(let provider, _) = id {
      "\(provider) · \(tokens)"
    } else {
      tokens
    }
  }
}
