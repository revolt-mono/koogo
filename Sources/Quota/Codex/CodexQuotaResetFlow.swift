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
  enum Step: Equatable {
    case confirming(idempotencyKey: UUID, rejection: ToolFailure? = nil)
    case submitting
    case unconfirmed(idempotencyKey: UUID, ToolFailure)
    case nothingToReset
    case noCredit
  }

  struct Row: Equatable {
    enum State: Equatable {
      case available
      case active(Step)
      case used
    }

    let credit: QuotaSnapshot.ResetCredit
    let state: State
  }

  enum Submission: Equatable {
    case first(CodexQuotaResetAttempt)
    case retry(CodexQuotaResetAttempt)

    var attempt: CodexQuotaResetAttempt {
      switch self {
      case .first(let attempt),
           .retry(let attempt):
        attempt
      }
    }
  }

  var isIdle: Bool {
    active == nil && used.isEmpty
  }

  var submission: Submission? {
    guard let active else { return nil }
    return switch active.step {
    case .confirming(let key, _):
      .first(CodexQuotaResetAttempt(credit: active.credit, idempotencyKey: key))
    case .unconfirmed(let key, _):
      .retry(CodexQuotaResetAttempt(credit: active.credit, idempotencyKey: key))
    case .submitting,
         .nothingToReset,
         .noCredit:
      nil
    }
  }

  func canSelect(_ credit: QuotaSnapshot.ResetCredit) -> Bool {
    !hasPendingReset && used[credit.id] == nil
  }

  func rows(for credits: QuotaSnapshot.ResetCredits?) -> [Row] {
    var rows = [String: Row]()
    for credit in credits?.credits ?? [] {
      rows[credit.id] = Row(credit: credit, state: .available)
    }
    for (id, credit) in used {
      rows[id] = Row(credit: credit, state: .used)
    }
    if let active {
      rows[active.credit.id] = Row(credit: active.credit, state: .active(active.step))
    }
    return rows.values.sorted { $0.credit.expirationOrder < $1.credit.expirationOrder }
  }

  mutating func confirm(_ attempt: CodexQuotaResetAttempt) {
    active = Active(credit: attempt.credit, step: .confirming(idempotencyKey: attempt.idempotencyKey))
  }

  mutating func submit(_ submission: Submission) {
    active = Active(credit: submission.attempt.credit, step: .submitting)
  }

  mutating func settle(_ submission: Submission, with result: CodexQuotaResetResult) {
    let attempt = submission.attempt
    let step: Step? =
      switch (result, submission) {
      case (.success(.reset), _),
           (.success(.alreadyRedeemed), _):
        nil
      case (.success(.nothingToReset), _):
        .nothingToReset
      case (.success(.noCredit), _):
        .noCredit
      case (.failure(.unconfirmed(let failure)), _),
           (.failure(.rejected(let failure)), .retry):
        .unconfirmed(idempotencyKey: attempt.idempotencyKey, failure)
      case (.failure(.rejected(let failure)), .first):
        .confirming(idempotencyKey: attempt.idempotencyKey, rejection: failure)
      }
    if let step {
      active = Active(credit: attempt.credit, step: step)
    } else {
      used[attempt.credit.id] = attempt.credit
      active = nil
    }
  }

  mutating func reconcile(with credits: QuotaSnapshot.ResetCredits?, at date: Date) {
    guard let active, case .confirming(_, let rejection) = active.step else { return }
    let isKept =
      if let credits {
        credits.canUse(active.credit, at: date)
      } else {
        rejection != nil
      }
    if !isKept {
      self.active = nil
    }
  }

  mutating func dropRefusal() {
    switch active?.step {
    case .nothingToReset,
         .noCredit:
      active = nil
    case .confirming,
         .submitting,
         .unconfirmed,
         nil:
      break
    }
  }

  mutating func dismiss() {
    used.removeAll()
    if !hasPendingReset {
      active = nil
    }
  }

  private struct Active {
    let credit: QuotaSnapshot.ResetCredit
    let step: Step
  }

  private var active: Active?
  private var used = [String: QuotaSnapshot.ResetCredit]()

  private var hasPendingReset: Bool {
    switch active?.step {
    case .submitting,
         .unconfirmed:
      true
    case .confirming,
         .nothingToReset,
         .noCredit,
         nil:
      false
    }
  }
}
