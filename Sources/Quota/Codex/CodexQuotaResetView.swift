import PanelUI
import SwiftUI

struct CodexQuotaResetView: View {
  var body: some View {
    PanelDisclosure { _ in
      HStack(spacing: 6 * panelScale) {
        if let credits = quota.codexResetCredits {
          Text("\(credits.availableCount) banked \(credits.availableCount == 1 ? "reset" : "resets")")
            .monospacedDigit()
        } else {
          Text("Banked resets")
        }

        Spacer(minLength: 0)

        Image(systemName: "chevron.right")
          .scaledFont(.system(size: 7, weight: .semibold))
          .foregroundStyle(.secondary)
      }
      .lineLimit(1)
      .padding(.horizontal, 8 * panelScale)
      .frame(height: 18 * panelScale)
      .glassEffect(.regular.interactive(), in: .capsule)
    } content: {
      CodexQuotaResetDetail()
    }
    .accessibilityLabel("Banked reset details")
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(QuotaModel.self) private var quota
}

private struct CodexQuotaResetDetail: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 10 * panelScale) {
      PanelPopoverHeader("Banked resets") {
        Button {
          quota.reload(.codex)
        } label: {
          Image(systemName: "arrow.clockwise")
            .frame(width: 16 * panelScale, height: 16 * panelScale, alignment: .trailing)
            .contentShape(.rect)
        }
        .buttonStyle(.panel)
        .accessibilityLabel("Refresh")
        .disabled(quota.statuses[.codex].isBusy)
      }

      let rows = quota.codexResetRows
      if !rows.isEmpty {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
          let now = quota.now()
          VStack(spacing: 12 * panelScale) {
            ForEach(rows, id: \.credit.id) { row in
              CodexQuotaResetRow(row: row, now: now)
            }
          }
        }
        .onLocalEvent(.leftMouseDown) { event, view in
          event.clickCount > 1 && event.isInside(view) ? nil : event
        }
      } else if let credits = quota.codexResetCredits, credits.availableCount > 0 {
        Text("Details unavailable. Refresh to load.")
          .foregroundStyle(.secondary)
      } else {
        Text("None available")
          .foregroundStyle(.secondary)
      }
    }
    .transaction { $0.animation = nil }
    .onDisappear(perform: quota.dismissCodexResets)
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(QuotaModel.self) private var quota
}

private struct CodexQuotaResetRow: View {
  let row: CodexQuotaResetFlow.Row
  let now: Date

  var body: some View {
    let status = status
    HStack(spacing: 12 * panelScale) {
      VStack(alignment: .leading, spacing: 2 * panelScale) {
        Text(row.credit.title)
          .scaledFont(.panelTitle)

        Text(status.text)
          .foregroundStyle(status.isWarning ? Color.panelOrange : .secondary)
          .lineLimit(1)
          .tooltip(status.help)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      CodexQuotaResetControl(row: row, now: now)
    }
  }

  private struct Status {
    let text: String
    var help: String?
    var isWarning = false
  }

  private static let expiryWarning: TimeInterval = 48 * 3_600

  @Environment(\.panelScale) private var panelScale

  private var expiry: Status {
    guard let expiration = row.credit.expiresAt else { return Status(text: "Does not expire") }
    let date = expiration.formatted(.displayDay.hour().minute())
    return Status(
      text: row.credit.canUse(at: now) ? "Expires \(date)" : "Expired \(date)",
      help: expiration.formatted(.display(date: .complete, time: .shortened)),
      isWarning: expiration.timeIntervalSince(now) <= Self.expiryWarning,
    )
  }

  private var status: Status {
    switch row.state {
    case .available: expiry

    case .active(.confirming) where !row.credit.canUse(at: now),
         .active(.nothingToReset) where !row.credit.canUse(at: now): expiry

    case .active(.confirming(_, nil)): Status(text: "This can't be undone")

    case .active(.confirming(_, let rejection?)):
      Status(text: "Not used. \(rejection.codexResetMessage)", isWarning: true)

    case .active(.submitting): Status(text: "Resetting usage")

    case .active(.unconfirmed(_, let failure)):
      Status(
        text: "Outcome unknown. Safe to retry.",
        help: "\(failure.codexResetMessage) The reset may have gone through. Retrying won't spend twice.",
        isWarning: true,
      )

    case .active(.nothingToReset): Status(text: "Nothing to reset. Not used.")

    case .active(.noCredit): Status(text: "No longer available")

    case .used: Status(text: "Usage limits reset")
    }
  }
}

private struct CodexQuotaResetControl: View {
  let row: CodexQuotaResetFlow.Row
  let now: Date

  var body: some View {
    let animation: Animation? = reduceMotion ? nil : .smooth(duration: 0.36)
    ZStack {
      Group {
        switch row.state {
        case .available,
             .active(.nothingToReset):
          button("Use", isEnabled: quota.canUseCodexReset(row.credit, at: now)) {
            withAnimation(animation) { quota.beginCodexReset(row.credit) }
          }

        case .active(.confirming(let key, let rejection)):
          button(
            rejection == nil ? "Confirm" : "Retry",
            tint: rejection == nil ? .red : .accentColor,
            isEnabled: quota.canUseCodexReset(row.credit, at: now),
          ) {
            withAnimation(animation) { quota.submitCodexReset(.first(attempt(key))) }
          }
          .accessibilityHint("This consumes one banked reset for eligible usage limits. This can't be undone.")

        case .active(.unconfirmed(let key, _)):
          button("Retry", isEnabled: !quota.statuses[.codex].isBusy) {
            withAnimation(animation) { quota.submitCodexReset(.retry(attempt(key))) }
          }

        case .active(.submitting):
          Image(systemName: "progress.indicator")
            .scaledFont(.panelTitle)
            .symbolEffect(.variableColor.iterative, options: .repeat(.continuous))
            .accessibilityLabel("Resetting usage and refreshing quota")

        case .used:
          Text("Done")
            .scaledFont(.panelTitle)
            .foregroundStyle(.panelGreen)

        case .active(.noCredit):
          EmptyView()
        }
      }
      .transition(.blurReplace)
    }
    .frame(width: 56 * panelScale, height: 20 * panelScale)
    .animation(animation, value: row)
    .geometryGroup()
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(QuotaModel.self) private var quota

  private func attempt(_ idempotencyKey: UUID) -> CodexQuotaResetAttempt {
    CodexQuotaResetAttempt(credit: row.credit, idempotencyKey: idempotencyKey)
  }

  private func button(
    _ title: String,
    tint: Color = .accentColor,
    isEnabled: Bool,
    action: @escaping () -> Void,
  ) -> some View {
    Button(action: action) {
      Text(title)
        .scaledFont(.panelTitle)
        .frame(width: 56 * panelScale, height: 20 * panelScale)
        .contentShape(.capsule)
        .glassEffect(.regular.tint(tint).interactive(isEnabled), in: .capsule)
    }
    .buttonStyle(.panel)
    .disabled(!isEnabled)
  }
}

extension ToolFailure {
  fileprivate var codexResetMessage: String {
    switch self {
    case .methodNotFound:
      "Update Codex first."
    case .rpc(let code):
      "Codex error \(code)."
    case .notFound:
      "Codex not found."
    case .upstreamDenied(.restrictedRegion):
      "Region not supported."
    case .upstreamDenied(.unknownRegion):
      "Region unknown."
    case .timedOut,
         .closed,
         .invalidMessage:
      "Request failed."
    }
  }
}
