import KoogoCore
import PanelUI
import Providers
import QuickActions
import Quota
import SwiftUI
import Usage

struct UsagePage: View {
  let maxHeight: CGFloat
  let isShown: Bool

  var body: some View {
    let usageProviders = preferences.usageProviders
    let quotaProviders = preferences.quotaProviders
    let awaitedQuota = quotaProviders.filter { quotaModel.statuses[$0].isAwaitingFirstReading }
    let dueQuota = isShown ? quotaProviders : awaitedQuota
    PanelPageContent(value: awaitedQuota.isEmpty ? usageModel.snapshot : nil, loadingText: "Loading…") { snapshot in
      VStack(spacing: Self.cardsGapExcludingScrollMargin) {
        VStack(spacing: Self.headerGap) {
          UsageSummaryView(summary: snapshot.summary)

          QuickActionsControl()
        }
        .padding(.horizontal, PanelLayout.inset)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { headerHeight = $0 }

        ProviderCards(
          cards: preferences.order.compactMap { provider in
            snapshot.providers[provider].map { (provider: provider, usage: $0) }
          },
          maxHeight: max(maxHeight - headerHeight - Self.cardsGapExcludingScrollMargin, 0),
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

  private static let headerGap: CGFloat = 20
  private static let cardsGapExcludingScrollMargin = headerGap - PanelLayout.pageScrollMargins.top

  @Environment(ProviderPreferences.self) private var preferences
  @Environment(UsageModel.self) private var usageModel
  @Environment(QuotaModel.self) private var quotaModel
  @State private var headerHeight: CGFloat = 0
}

private struct ProviderCards: View {
  let cards: [(provider: Provider, usage: ProviderUsageSnapshot)]
  let maxHeight: CGFloat

  var body: some View {
    let margins = PanelLayout.pageScrollMargins

    ScrollView {
      VStack(spacing: PanelLayout.gap) {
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
      .onGeometryChange(for: CGFloat.self, of: \.size.height) { cardsHeight = $0 }
      .motionAnimation(.smooth(duration: 0.25), value: quotaModel.statuses)
    }
    .panelPageScroll()
    .frame(height: min((margins.top + cardsHeight + margins.bottom).rounded(.up), maxHeight))
  }

  @Environment(QuotaModel.self) private var quotaModel
  @State private var cardsHeight: CGFloat = 0
}
