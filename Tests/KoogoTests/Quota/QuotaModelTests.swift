import KoogoCore
import Testing

@testable import Quota

@MainActor
struct QuotaModelTests {
  @Test
  func `refreshes coalesce and only reload bypasses the cooldown`() async throws {
    let source = ScriptedQuotaSource([.available(.stub(1)), .available(.stub(2))])
    let model = QuotaModel(sources: .scripted(claude: source))

    model.refresh([.claude])
    model.reload(.claude)
    #expect(model.statuses[.claude] == .reading(last: nil))
    try await Poll.until { !model.statuses[.claude].isBusy }
    #expect(model.statuses[.claude].latest == .available(.stub(1)))

    model.refresh([.claude])
    #expect(!model.statuses[.claude].isBusy)
    #expect(source.loads.withLock { $0 } == 1)

    model.reload(.claude)
    #expect(model.statuses[.claude] == .reading(last: .available(.stub(1))))
    try await Poll.until { !model.statuses[.claude].isBusy }
    #expect(model.statuses[.claude].latest == .available(.stub(2)))
  }

  @Test
  func `failures keep the last reading while in flight replace a snapshot and end the cooldown`() async throws {
    let source = ScriptedQuotaSource([
      .unavailable(.timedOut),
      .available(.stub(1)),
      .unavailable(.sessionFailed),
      .available(.stub(2)),
    ])
    let model = QuotaModel(sources: .scripted(claude: source))

    model.refresh([.claude])
    try await Poll.until { !model.statuses[.claude].isBusy }
    #expect(model.statuses[.claude].latest == .unavailable(.timedOut))

    model.refresh([.claude])
    #expect(model.statuses[.claude].latest == .unavailable(.timedOut))
    try await Poll.until { !model.statuses[.claude].isBusy }
    #expect(model.statuses[.claude].latest == .available(.stub(1)))

    model.reload(.claude)
    #expect(model.statuses[.claude].latest == .available(.stub(1)))
    try await Poll.until { !model.statuses[.claude].isBusy }
    #expect(model.statuses[.claude].latest == .unavailable(.sessionFailed))

    model.refresh([.claude])
    try await Poll.until { !model.statuses[.claude].isBusy }
    #expect(model.statuses[.claude].latest == .available(.stub(2)))
  }

  @Test
  func `cooldown ends a minute after a reading and a day after a refusal`() {
    let readAt = ContinuousClock.now
    let cooldowns: [(QuotaReading, Duration)] = [
      (.available(.stub()), .seconds(60)),
      (.unavailable(.noPlan), .seconds(24 * 60 * 60)),
    ]

    for (reading, cooldown) in cooldowns {
      let status = QuotaStatus.read(reading, since: readAt)
      #expect(!status.isDue(at: readAt + cooldown - .milliseconds(1)), "\(reading)")
      #expect(status.isDue(at: readAt + cooldown), "\(reading)")
    }
    #expect(QuotaStatus.read(.unavailable(.timedOut), since: readAt).isDue(at: readAt))
  }

  @Test
  func `only the requested providers are read`() async throws {
    let claude = ScriptedQuotaSource([.available(.stub())])
    let codex = ScriptedQuotaSource()
    let model = QuotaModel(sources: .scripted(codex: codex, claude: claude))

    model.refresh([.claude])
    try await Poll.until { !model.statuses[.claude].isBusy }

    #expect(model.statuses[.claude].latest == .available(.stub()))
    #expect(model.statuses[.codex] == .unread)
    #expect(codex.loads.withLock { $0 } == 0)
  }
}
