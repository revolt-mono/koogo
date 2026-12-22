import KoogoCore
import PanelUI
import SwiftUI

package struct QuotaSection: View {
  package init(provider: QuotaProvider) {
    self.provider = provider
  }

  package var body: some View {
    let reading = quotaModel.statuses[provider].latest
    let windows = reading?.snapshot?.windows ?? []
    let credits = reading?.snapshot?.credits
    let showsReset = provider == .codex && (reading?.snapshot?.resetCredits != nil || !quotaModel.codexReset.isIdle)
    if !windows.isEmpty || credits != nil || showsReset || reading?.denial != nil {
      VStack(spacing: 8) {
        if let denial = reading?.denial {
          Text(denial.message)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        if !windows.isEmpty {
          let column = GridItem(.flexible(), spacing: PanelLayout.columnGap, alignment: .top)
          LazyVGrid(columns: Array(repeating: column, count: min(windows.count, 3)), spacing: 8) {
            ForEach(windows.enumerated(), id: \.offset) { _, window in
              QuotaWindowCell(provider: provider.provider, window: window)
            }
          }
        }

        if credits != nil || showsReset {
          HStack(spacing: PanelLayout.columnGap) {
            if let credits {
              QuotaCreditsRow(credits: credits)
                .frame(maxWidth: .infinity)
            }

            if showsReset {
              CodexQuotaResetView()
                .frame(maxWidth: .infinity)
            }
          }
          .frame(height: 18)
        }
      }
      .font(.panelCaption)
    }
  }

  @Environment(QuotaModel.self) private var quotaModel

  private let provider: QuotaProvider
}

private struct QuotaWindowCell: View {
  let provider: Provider
  let window: QuotaWindow

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      PanelMeterLabel(window.title, value: "\(window.usedPercent)%")
        .tooltip(window.title)

      ProgressView(value: Double(window.usedPercent), total: 100)
        .progressViewStyle(.panel)
        .accessibilityLabel("\(provider.title) \(window.title)")
        .accessibilityValue("\(window.usedPercent) percent used")

      if let resetsAt = window.resetsAt {
        QuotaDeadlineLabel(deadline: resetsAt)
          .frame(height: 11)
      }
    }
    .lineLimit(1)
  }
}

private struct QuotaCreditsRow: View {
  let credits: QuotaSnapshot.Credits

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Text("Credits")
        .foregroundStyle(.secondary)

      Spacer(minLength: 0)

      switch credits {
      case .balance(let balance):
        Text(balance, format: .number.precision(.fractionLength(0...2)))
      case .available:
        Text("Available")
      case .unlimited:
        Text("Unlimited")
      }
    }
    .monospacedDigit()
    .lineLimit(1)
  }
}

private struct QuotaDeadlineLabel: View {
  let deadline: Date

  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { timeline in
      Text(deadline.quotaResetText(at: timeline.date))
    }
    .foregroundStyle(.secondary)
    .tooltip(deadline.formatted(.display(date: .complete, time: .shortened)))
  }
}

extension Date {
  func quotaResetText(at now: Date) -> String {
    let remaining = Duration.seconds(timeIntervalSince(now))
    guard remaining >= .seconds(60) else {
      return "Resets soon"
    }
    return "\(remaining.formatted(.displayUnits(allowed: [.days, .hours, .minutes]))) left"
  }
}

extension ProviderUpstreamAccess.Denial {
  fileprivate var message: String {
    switch self {
    case .restrictedRegion: "Provider access paused in this region."
    case .unknownRegion: "Provider access paused. Region unknown."
    }
  }
}
