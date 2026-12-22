import Foundation
import KoogoCore
import Observation

@MainActor
@Observable
package final class QuotaModel {
  package init(sources: QuotaSources = .production, now: @escaping @MainActor () -> Date = { .now }) {
    self.sources = sources
    self.now = now
  }

  package private(set) var statuses = EnumMap<QuotaProvider, QuotaStatus> { _ in .unread }

  package func refresh(_ providers: [QuotaProvider]) {
    let instant = ContinuousClock.now
    for provider in providers where statuses[provider].isDue(at: instant) {
      reload(provider)
    }
  }

  let now: @MainActor () -> Date
  private(set) var codexReset = CodexQuotaResetFlow()

  var codexResetCredits: QuotaSnapshot.ResetCredits? {
    statuses[.codex].latest?.snapshot?.resetCredits
  }

  var codexResetRows: [CodexQuotaResetFlow.Row] {
    codexReset.rows(for: codexResetCredits)
  }

  func reload(_ provider: QuotaProvider) {
    guard statuses[provider].beginReading() else { return }
    if provider == .codex {
      codexReset.dropRefusal()
    }
    Task {
      let reading = await sources[provider].load()
      finish(reading, for: provider)
    }
  }

  func canUseCodexReset(_ credit: QuotaSnapshot.ResetCredit, at date: Date) -> Bool {
    !statuses[.codex].isBusy && codexReset.canSelect(credit) && codexResetCredits?.canUse(credit, at: date) == true
  }

  func beginCodexReset(_ credit: QuotaSnapshot.ResetCredit) {
    guard codexReset.submission?.attempt.credit != credit, canUseCodexReset(credit, at: now()) else { return }
    codexReset.phase = .confirming(CodexQuotaResetAttempt(credit: credit, idempotencyKey: UUID()))
  }

  func dismissCodexResets() {
    codexReset.dismiss()
  }

  func submitCodexReset(_ submission: CodexQuotaResetFlow.Submission) {
    codexReset.reconcile(with: codexResetCredits, at: now())
    guard codexReset.submission == submission, canSend(submission), statuses[.codex].beginReading() else { return }
    codexReset.phase = .submitting(submission.attempt.credit)
    Task {
      let result = await sources.codex.consume(submission.attempt)
      let reading = await sources.codex.load()
      codexReset.settle(submission, with: result)
      finish(reading, for: .codex)
    }
  }

  private let sources: QuotaSources

  private func canSend(_ submission: CodexQuotaResetFlow.Submission) -> Bool {
    switch submission {
    case .first(let attempt): canUseCodexReset(attempt.credit, at: now())
    case .retry: true
    }
  }

  private func finish(_ reading: QuotaReading, for provider: QuotaProvider) {
    reading.log(for: provider)
    statuses[provider] = .read(reading, since: .now)
    if provider == .codex {
      codexReset.reconcile(with: reading.snapshot?.resetCredits, at: now())
    }
  }
}
