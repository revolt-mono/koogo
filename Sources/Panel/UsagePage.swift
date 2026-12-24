import KoogoCore
import PanelUI
import Providers
import Quota
import SwiftUI
import Usage

struct UsagePage: View {
  let isShown: Bool

  var body: some View {
    let usageProviders = preferences.usageProviders
    let quotaProviders = preferences.quotaProviders
    let awaitedQuota = quotaProviders.filter { quotaModel.statuses[$0].isAwaitingFirstReading }
    let dueQuota = isShown ? quotaProviders : awaitedQuota
    PanelPageContent(value: awaitedQuota.isEmpty ? usageModel.snapshot : nil, loadingText: "Loading…") { snapshot in
      VStack(spacing: Self.cardsGapExcludingScrollMargin * panelScale) {
        UsageSummaryView(summary: snapshot.summary)
          .padding(.horizontal, (PanelLayout.inset + PanelLayout.cardInset) * panelScale)
          .padding(.top, PanelLayout.gap * panelScale)

        ProviderCards(
          cards: preferences.order.compactMap { provider in
            snapshot.providers[provider].map { (provider: provider, usage: $0) }
          }
        )
      }
    }
    .task(id: usageProviders) {
      usageModel.refresh(usageProviders)
    }
    .task(id: dueQuota) {
      quotaModel.refresh(dueQuota)
    }
  }

  private static let cardsGapExcludingScrollMargin = 16 - PanelLayout.pageScrollMargins.top

  @Environment(\.panelScale) private var panelScale
  @Environment(ProviderPreferences.self) private var preferences
  @Environment(UsageModel.self) private var usageModel
  @Environment(QuotaModel.self) private var quotaModel
}

private struct ProviderCards: View {
  let cards: [(provider: Provider, usage: ProviderUsageSnapshot)]

  var body: some View {
    ScrollView {
      VStack(spacing: PanelLayout.sectionGap * panelScale) {
        ForEach(cards, id: \.provider) { card in
          let quota = card.provider.quota
          ProviderUsageCard(
            provider: card.provider,
            usage: card.usage,
            plan: quota.flatMap { quotaModel.statuses[$0].plan },
          ) {
            if let quota {
              QuotaSection(provider: quota)
            }
          }
        }
      }
      .motionAnimation(.smooth(duration: 0.25), value: quotaModel.statuses)
    }
    .panelPageScroll()
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(QuotaModel.self) private var quotaModel
}
