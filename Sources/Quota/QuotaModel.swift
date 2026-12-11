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
  private(set) var codexReset = CodexQuotaResetFlow.idle

  var codexResetCredits: QuotaSnapshot.ResetCredits? {
    statuses[.codex].latest?.snapshot?.resetCredits
  }

  func reload(_ provider: QuotaProvider) {
    guard statuses[provider].beginReading() else { return }
    Task {
      let reading = await sources[provider].load()
      finish(reading, for: provider)
    }
  }

  func canUseCodexReset(_ credit: QuotaSnapshot.ResetCredit) -> Bool {
    !statuses[.codex].isBusy && codexReset.acceptsChoice && credit.canUse(at: now())
  }

  func beginCodexReset(creditID: String) {
    guard let credit = codexResetCredits?.credit(id: creditID), canUseCodexReset(credit) else {
      return
    }
    codexReset = .confirming(CodexQuotaResetAttempt(credit: credit, idempotencyKey: UUID()))
  }

  func cancelCodexReset() {
    codexReset.cancel()
  }

  func submitCodexReset() {
    codexReset.reconcile(with: codexResetCredits, at: now())
    guard let submission = codexReset.submission, statuses[.codex].beginReading() else { return }
    codexReset = .submitting
    Task {
      let result = await sources.codex.consume(submission.attempt)
      let reading = await sources.codex.load()
      codexReset = submission.settled(by: result)
      finish(reading, for: .codex)
    }
  }

  private let sources: QuotaSources

  private func finish(_ reading: QuotaReading, for provider: QuotaProvider) {
    reading.log(for: provider)
    statuses[provider] = .read(reading, since: .now)
    if provider == .codex {
      codexReset.reconcile(with: reading.snapshot?.resetCredits, at: now())
    }
  }
}
