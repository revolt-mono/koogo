import Foundation
import KoogoCore
import Testing

@testable import Quota

@MainActor
struct CodexQuotaResetFlowTests {
  @Test
  func `a dismissed confirmation cannot authorize another attempt on the same credit`() async throws {
    let source = ScriptedQuotaSource([.available(snapshot())])
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.beginCodexReset(.stub)
    #expect(model.codexReset.submission == .first(attempt))
    model.dismissCodexResets()
    #expect(model.codexReset.isIdle)
    let next = try select(in: model)
    model.submitCodexReset(.first(attempt))
    #expect(model.codexResetRows == [.confirming(next)])
    #expect(source.consumed.withLock { $0 } == [])
  }

  @Test
  func `switching rows invalidates the previous confirmation without spending a reset`() async throws {
    let other = QuotaSnapshot.ResetCredit(id: "credit-b", title: "Usage reset", expiresAt: nil)
    let source = ScriptedQuotaSource(
      [.available(snapshot(credits: [.stub, other])), .available(snapshot())],
      consumes: [.success(.reset)],
    )
    let model = try await loadModel(source)
    let first = try select(in: model)
    let second = try select(other, in: model)

    model.submitCodexReset(.first(first))
    #expect(model.codexReset.submission == .first(second))
    #expect(source.consumed.withLock { $0 } == [])

    model.submitCodexReset(.first(second))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(source.consumed.withLock { $0 } == [second])
    #expect(model.codexResetRows == [.available(.stub), .used(other)])

    model.dismissCodexResets()
    #expect(model.codexResetRows == [.available(.stub)])
  }

  @Test
  func `confirmation for a credit that expires before submit is refused`() async throws {
    var now = Date.distantPast
    let source = ScriptedQuotaSource([.available(snapshot())])
    let model = try await loadModel(source, now: { now })
    let attempt = try select(in: model)

    now = try #require(attempt.credit.expiresAt)
    model.submitCodexReset(.first(attempt))
    #expect(model.codexReset.isIdle)
    #expect(source.consumed.withLock { $0 } == [])
  }

  @Test
  func `consume is single flight and forces authoritative refresh inside cooldown`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .available(snapshot(usedPercent: 17, credits: []))],
      consumes: [.success(.reset)],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.submitCodexReset(.first(attempt))
    model.submitCodexReset(.first(attempt))
    model.beginCodexReset(.stub)
    model.reload(.codex)
    #expect(model.codexResetRows == [.active(.stub, .submitting)])
    try await Poll.until { !model.statuses[.codex].isBusy }

    #expect(model.codexResetRows == [.used(.stub)])
    let shown = try #require(model.statuses[.codex].latest?.snapshot)
    #expect(shown.windows["Session"]?.usedPercent == 17)
    #expect(shown.resetCredits?.availableCount == 0)
    #expect(source.consumed.withLock { $0 } == [attempt])
    #expect(source.loads.withLock { $0 } == 2)
  }

  @Test
  func `a reply without redemption explains itself on the row of its credit until the next refresh`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .available(snapshot()), .available(snapshot(credits: [])), .available(snapshot())],
      consumes: [.success(.nothingToReset), .success(.noCredit)],
    )
    let model = try await loadModel(source)
    let first = try select(in: model)
    model.submitCodexReset(.first(first))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.active(.stub, .nothingToReset)])

    let second = try select(in: model)
    model.submitCodexReset(.first(second))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.active(.stub, .noCredit)])

    model.reload(.codex)
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.available(.stub)])
  }

  @Test
  func `successful consume and failed refresh remain separate and refresh can recover`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .unavailable(.sessionFailed), .available(snapshot(credits: []))],
      consumes: [.success(.reset)],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.submitCodexReset(.first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }

    #expect(model.codexResetRows == [.used(.stub)])
    #expect(model.statuses[.codex].latest == .unavailable(.sessionFailed))

    model.reload(.codex)
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetCredits?.availableCount == 0)
    #expect(model.codexResetRows == [.used(.stub)])
    #expect(source.consumed.withLock { $0 } == [attempt])
  }

  @Test
  func `lost response keeps intent across refresh and retries identical request`() async throws {
    let other = QuotaSnapshot.ResetCredit(id: "credit-b", title: "Full reset", expiresAt: nil)
    let afterConsume = QuotaReading.available(snapshot(credits: [other]))
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .available(snapshot()), afterConsume, afterConsume, afterConsume],
      consumes: [.failure(.unconfirmed(.closed)), .failure(.rejected(.timedOut)), .success(.alreadyRedeemed)],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.submitCodexReset(.first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows.contains(.unconfirmed(attempt, .closed)))

    model.submitCodexReset(.first(attempt))
    model.dismissCodexResets()
    model.beginCodexReset(.stub)
    #expect(model.codexResetRows.contains(.unconfirmed(attempt, .closed)))
    model.reload(.codex)
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.unconfirmed(attempt, .closed), .available(other)])
    model.beginCodexReset(other)
    #expect(model.codexResetRows.contains(.unconfirmed(attempt, .closed)))
    #expect(source.consumed.withLock { $0 } == [attempt])

    model.submitCodexReset(.retry(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows.contains(.unconfirmed(attempt, .timedOut)))
    #expect(source.consumed.withLock { $0 } == [attempt, attempt])

    model.submitCodexReset(.retry(attempt))
    #expect(model.codexResetRows == [.active(.stub, .submitting), .available(other)])
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.used(.stub), .available(other)])
    #expect(source.consumed.withLock { $0 } == [attempt, attempt, attempt])
  }

  @Test
  func `a rejection outlives a failed refresh and cannot be resent until credits are read again`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .unavailable(.timedOut), .available(snapshot())],
      consumes: [.failure(.rejected(.timedOut))],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.submitCodexReset(.first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.statuses[.codex].latest == .unavailable(.timedOut))
    #expect(model.codexResetRows == [.confirming(attempt, rejection: .timedOut)])
    model.submitCodexReset(.first(attempt))
    #expect(source.consumed.withLock { $0 } == [attempt])

    model.reload(.codex)
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.confirming(attempt, rejection: .timedOut)])
    #expect(model.canUseCodexReset(.stub, at: model.now()))
  }

  @Test
  func `rejected consume keeps the confirmation while its credit survives`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .available(snapshot())],
      consumes: [.failure(.rejected(.rpc(code: -32601)))],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.submitCodexReset(.first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetRows == [.confirming(attempt, rejection: .rpc(code: -32601))])
    model.beginCodexReset(.stub)
    #expect(model.codexResetRows == [.confirming(attempt, rejection: .rpc(code: -32601))])
  }

  @Test
  func `rejected consume drops confirmation when read removes credit`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .available(snapshot(credits: []))],
      consumes: [.failure(.rejected(.closed))],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.submitCodexReset(.first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }

    #expect(model.codexReset.isIdle)
    #expect(model.codexResetCredits?.availableCount == 0)
  }

  @Test
  func `refresh invalidates confirmation when the chosen credit changes or disappears`() async throws {
    let changed = QuotaSnapshot.ResetCredit(id: "credit-a", title: "Usage reset", expiresAt: nil)
    for credits in [[changed], [], nil] as [[QuotaSnapshot.ResetCredit]?] {
      let source = ScriptedQuotaSource(
        [.available(snapshot()), .available(snapshot(credits: credits))]
      )
      let model = try await loadModel(source)
      let attempt = try select(in: model)
      model.reload(.codex)
      try await Poll.until { !model.statuses[.codex].isBusy }
      #expect(model.codexReset.isIdle)
      model.submitCodexReset(.first(attempt))
      #expect(source.consumed.withLock { $0 } == [])
    }
  }

  @Test
  func `pending read must finish before consume can start`() async throws {
    let source = ScriptedQuotaSource(
      [.available(snapshot()), .available(snapshot()), .available(snapshot())],
      consumes: [.success(.reset)],
    )
    let model = try await loadModel(source)
    let attempt = try select(in: model)
    model.reload(.codex)
    model.submitCodexReset(.first(attempt))
    #expect(model.statuses[.codex].isBusy)
    #expect(model.codexReset.submission == .first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(source.consumed.withLock { $0 } == [])
    model.submitCodexReset(.first(attempt))
    try await Poll.until { !model.statuses[.codex].isBusy }
    model.beginCodexReset(.stub)
    #expect(model.codexResetRows == [.used(.stub)])
    #expect(source.consumed.withLock { $0 } == [attempt])
  }

  private func select(
    _ credit: QuotaSnapshot.ResetCredit = .stub,
    in model: QuotaModel,
  ) throws -> CodexQuotaResetAttempt {
    model.beginCodexReset(credit)
    let attempt = try #require(model.codexReset.submission?.attempt)
    #expect(attempt.credit == credit)
    #expect(model.codexResetRows.contains(.confirming(attempt)))
    return attempt
  }

  private func loadModel(
    _ source: ScriptedQuotaSource,
    now: @escaping @MainActor () -> Date = { .now },
  ) async throws -> QuotaModel {
    let model = QuotaModel(sources: .scripted(codex: source), now: now)
    model.reload(.codex)
    try await Poll.until { !model.statuses[.codex].isBusy }
    #expect(model.codexResetCredits != nil)
    return model
  }

  private func snapshot(
    usedPercent: Int = 25,
    credits: [QuotaSnapshot.ResetCredit]? = [.stub],
  ) -> QuotaSnapshot {
    QuotaSnapshot(
      windows: [QuotaWindow(title: "Session", usedPercent: Double(usedPercent), resetsAt: nil)],
      resetCredits: QuotaSnapshot.ResetCredits(availableCount: UInt64(credits?.count ?? 0), credits: credits),
    )!
  }
}

extension CodexQuotaResetFlow.Row {
  fileprivate static func available(_ credit: QuotaSnapshot.ResetCredit) -> Self {
    Self(credit: credit, state: .available)
  }

  fileprivate static func confirming(_ attempt: CodexQuotaResetAttempt, rejection: ToolFailure? = nil) -> Self {
    active(attempt.credit, .confirming(idempotencyKey: attempt.idempotencyKey, rejection: rejection))
  }

  fileprivate static func unconfirmed(_ attempt: CodexQuotaResetAttempt, _ failure: ToolFailure) -> Self {
    active(attempt.credit, .unconfirmed(idempotencyKey: attempt.idempotencyKey, failure))
  }

  fileprivate static func active(_ credit: QuotaSnapshot.ResetCredit, _ step: CodexQuotaResetFlow.Step) -> Self {
    Self(credit: credit, state: .active(step))
  }

  fileprivate static func used(_ credit: QuotaSnapshot.ResetCredit) -> Self {
    Self(credit: credit, state: .used)
  }
}
