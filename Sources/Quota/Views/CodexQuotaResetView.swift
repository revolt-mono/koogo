import PanelUI
import SwiftUI

struct CodexQuotaResetView: View {
  var body: some View {
    PanelDisclosure { _ in
      HStack(spacing: 4) {
        if let credits = quota.codexResetCredits {
          let noun = credits.availableCount == 1 ? "banked reset" : "banked resets"
          Text("\(Text("\(credits.availableCount)").foregroundStyle(.panelLabel)) \(noun) available")
            .monospacedDigit()
        } else {
          Text("Banked resets")
        }
        Spacer(minLength: 8)
        Image(systemName: "chevron.right")
      }
      .font(.system(size: 9, weight: .medium))
      .foregroundStyle(.secondary)
      .lineLimit(1)
    } content: {
      CodexQuotaResetDetail()
    }
    .accessibilityLabel("Banked reset details")
  }

  @Environment(QuotaModel.self) private var quota
}

private struct CodexQuotaResetDetail: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Banked resets")
          .fontWeight(.semibold)
        if let credits = quota.codexResetCredits {
          Text("\(credits.availableCount) available")
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button {
          quota.reload(.codex)
        } label: {
          Image(systemName: "arrow.clockwise")
            .font(.system(size: 11, weight: .medium))
            .frame(width: 16, height: 16)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel("Refresh")
        .disabled(quota.statuses[.codex].isBusy)
      }
      notice
      let rows = quota.codexResetRows
      if !rows.isEmpty {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
          let now = quota.now()
          VStack(spacing: 8) {
            ForEach(rows.enumerated(), id: \.element.credit.id) { index, row in
              if index > 0 {
                Divider()
              }
              CodexQuotaResetCreditRow(row: row, now: now)
            }
          }
        }
        .onLocalEvent(.leftMouseDown) { event, view in
          event.clickCount > 1 && event.isInside(view) ? nil : event
        }
      } else if let credits = quota.codexResetCredits, credits.availableCount > 0 {
        Text("Banked reset details are unavailable. Refresh to load them.")
          .foregroundStyle(.secondary)
      }
    }
    .controlSize(.small)
    .transaction { $0.animation = nil }
    .onDisappear(perform: quota.dismissCodexResets)
  }

  @Environment(QuotaModel.self) private var quota

  @ContentBuilder
  private var notice: some View {
    switch quota.codexReset.phase {
    case .idle,
         .submitting,
         .confirming(_, nil):
      EmptyView()

    case .confirming(_, let rejection?):
      Text("No banked reset was used. \(rejection.codexResetMessage)")
        .foregroundStyle(.orange)

    case .nothingToReset:
      Text("No eligible usage to reset. No banked reset was used.")

    case .noCredit:
      Text("This banked reset is no longer available.")

    case .unconfirmed(let attempt, let failure):
      VStack(alignment: .leading, spacing: 8) {
        Text(failure.codexResetMessage)
          .foregroundStyle(.orange)
        Text("Reset outcome not confirmed. Retry uses the same request to avoid spending twice.")
          .foregroundStyle(.secondary)
        Button("Retry same reset") {
          quota.submitCodexReset(.retry(attempt))
        }
        .buttonStyle(.glass)
        .disabled(quota.statuses[.codex].isBusy)
      }
    }
  }
}

private struct CodexQuotaResetCreditRow: View {
  let row: CodexQuotaResetFlow.Row
  let now: Date

  var body: some View {
    let credit = row.credit
    HStack(spacing: 8) {
      VStack(alignment: .leading, spacing: 2) {
        Text(credit.title)
          .fontWeight(.semibold)
        if let expiration = credit.expiresAt {
          let date = expiration.formatted(.display(date: .abbreviated, time: .shortened))
          Text(credit.canUse(at: now) ? "Expires \(date)" : "Expired \(date)")
            .foregroundStyle(expiration.timeIntervalSince(now) <= Self.expiryWarning ? Color.orange : .secondary)
        } else {
          Text("Does not expire").foregroundStyle(.secondary)
        }
      }
      Spacer(minLength: 0)
      CodexQuotaResetButton(row: row, now: now)
    }
  }

  private static let expiryWarning: TimeInterval = 48 * 3_600
}

private struct CodexQuotaResetButton: View {
  let row: CodexQuotaResetFlow.Row
  let now: Date

  var body: some View {
    let action = activate
    let isStatus = action == nil
    let animation: Animation? = reduceMotion ? nil : .smooth(duration: 0.36)
    Button {
      withAnimation(animation) {
        action?()
      }
    } label: {
      label
        .fontWeight(.medium)
        .transition(.blurReplace)
    }
    .buttonStyle(.glass)
    .buttonBorderShape(.capsule)
    .tint(tint)
    .fixedSize()
    .frame(width: 64, alignment: .trailing)
    .animation(animation, value: row)
    .geometryGroup()
    .disabled(!isStatus && !quota.canUseCodexReset(row.credit, at: now))
    .allowsHitTesting(!isStatus)
    .accessibilityRemoveTraits(isStatus ? .isButton : [])
    .accessibilityAddTraits(isStatus ? .isStaticText : [])
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(QuotaModel.self) private var quota

  private var activate: (() -> Void)? {
    switch row {
    case .available(let credit): { quota.beginCodexReset(credit) }
    case .confirming(let attempt): { quota.submitCodexReset(.first(attempt)) }
    case .submitting,
         .used: nil
    }
  }

  private var tint: Color? {
    switch row {
    case .confirming: .red
    case .used: .panelGreen
    case .available,
         .submitting: nil
    }
  }

  @ContentBuilder
  private var label: some View {
    switch row {
    case .available: Text("Use")

    case .confirming:
      Text("Confirm")
        .accessibilityHint("This consumes one banked reset for eligible usage limits. This can't be undone.")

    case .submitting:
      Image(systemName: "progress.indicator")
        .symbolEffect(.variableColor.iterative, options: .repeat(.continuous))
        .frame(width: 20, height: 14)
        .accessibilityLabel("Resetting usage and refreshing quota")

    case .used:
      Text("Done")
        .foregroundStyle(.white)
    }
  }
}

extension ToolFailure {
  fileprivate var codexResetMessage: String {
    switch self {
    case .methodNotFound:
      "This Codex version cannot use banked resets. Update Codex, then retry."
    case .rpc(let code):
      "Codex returned an error (code \(code))."
    case .notFound:
      "Codex wasn't found. Install Codex, then retry."
    case .upstreamDenied(let reason):
      reason.message
    case .timedOut,
         .closed,
         .invalidMessage:
      "The Codex request failed. Try again."
    }
  }
}
