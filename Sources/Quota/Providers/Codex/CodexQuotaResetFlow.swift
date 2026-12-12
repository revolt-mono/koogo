import Foundation

struct CodexQuotaResetAttempt: Equatable, Sendable {
  let credit: QuotaSnapshot.ResetCredit
  let idempotencyKey: UUID
}

enum CodexQuotaResetOutcome: String, Decodable, Sendable {
  case reset
  case alreadyRedeemed
  case nothingToReset
  case noCredit
}

typealias CodexQuotaResetResult = Result<CodexQuotaResetOutcome, CodexAppServer.CallError>

protocol CodexQuotaResetSource: QuotaSource {
  func consume(_ attempt: CodexQuotaResetAttempt) async -> CodexQuotaResetResult
}

struct CodexQuotaResetFlow {
  enum Phase: Equatable {
    case idle
    case confirming(CodexQuotaResetAttempt, rejection: ToolFailure? = nil)
    case submitting(QuotaSnapshot.ResetCredit)
    case unconfirmed(CodexQuotaResetAttempt, ToolFailure)
    case nothingToReset
    case noCredit
  }

  enum Row: Equatable {
    case available(QuotaSnapshot.ResetCredit)
    case confirming(CodexQuotaResetAttempt)
    case submitting(QuotaSnapshot.ResetCredit)
    case used(QuotaSnapshot.ResetCredit)

    var credit: QuotaSnapshot.ResetCredit {
      switch self {
      case .confirming(let attempt): attempt.credit
      case .available(let credit),
           .submitting(let credit),
           .used(let credit): credit
      }
    }
  }

  enum Submission: Equatable {
    case first(CodexQuotaResetAttempt)
    case retry(CodexQuotaResetAttempt)

    var attempt: CodexQuotaResetAttempt {
      switch self {
      case .first(let attempt),
           .retry(let attempt): attempt
      }
    }
  }

  var phase = Phase.idle

  var isIdle: Bool {
    phase == .idle && used.isEmpty
  }

  var submission: Submission? {
    switch phase {
    case .confirming(let attempt, _): .first(attempt)
    case .unconfirmed(let attempt, _): .retry(attempt)
    case .idle,
         .submitting,
         .nothingToReset,
         .noCredit: nil
    }
  }

  func canSelect(_ credit: QuotaSnapshot.ResetCredit) -> Bool {
    !hasPendingReset && used[credit.id] == nil
  }

  func rows(for credits: QuotaSnapshot.ResetCredits?) -> [Row] {
    var rows = used.mapValues(Row.used)
    for credit in credits?.credits ?? [] where rows[credit.id] == nil {
      rows[credit.id] = .available(credit)
    }
    switch phase {
    case .confirming(let attempt, _): rows[attempt.credit.id] = .confirming(attempt)
    case .submitting(let credit): rows[credit.id] = .submitting(credit)
    case .idle,
         .unconfirmed,
         .nothingToReset,
         .noCredit: break
    }
    return rows.values.sorted { $0.credit.expirationOrder < $1.credit.expirationOrder }
  }

  mutating func dismiss() {
    used.removeAll()
    if !hasPendingReset {
      phase = .idle
    }
  }

  mutating func reconcile(with credits: QuotaSnapshot.ResetCredits?, at date: Date) {
    if case .confirming(let attempt, _) = phase, credits?.canUse(attempt.credit, at: date) != true {
      phase = .idle
    }
  }

  mutating func settle(_ submission: Submission, with result: CodexQuotaResetResult) {
    let attempt = submission.attempt
    switch (result, submission) {
    case (.success(.reset), _),
         (.success(.alreadyRedeemed), _):
      used[attempt.credit.id] = attempt.credit
      phase = .idle

    case (.success(.nothingToReset), _): phase = .nothingToReset

    case (.success(.noCredit), _): phase = .noCredit

    case (.failure(.unconfirmed(let failure)), _),
         (.failure(.rejected(let failure)), .retry):
      phase = .unconfirmed(attempt, failure)

    case (.failure(.rejected(let failure)), .first):
      phase = .confirming(attempt, rejection: failure)
    }
  }

  private var used = [String: QuotaSnapshot.ResetCredit]()

  private var hasPendingReset: Bool {
    switch phase {
    case .submitting,
         .unconfirmed: true
    case .idle,
         .confirming,
         .nothingToReset,
         .noCredit: false
    }
  }
}
