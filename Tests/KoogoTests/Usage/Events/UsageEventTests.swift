import Foundation
import Testing

@testable import Koogo

struct UsageEventTests {
  @Test
  func `more tokens then more detail then the earlier time win in either order`() {
    let ladder = [
      copy(tokens: 30, outputTokens: 4, metadataCompleteness: 2),
      copy(tokens: 10, outputTokens: 5, metadataCompleteness: 0),
      copy(tokens: 9, outputTokens: 5, metadataCompleteness: 1),
      copy(tokens: 20, outputTokens: 5, metadataCompleteness: 1),
      copy(tokens: 20, outputTokens: 5, metadataCompleteness: 1, at: UsageFixture.timestamp - 1),
    ]

    for (partial, complete) in zip(ladder, ladder.dropFirst()) {
      for var events in [[complete, partial], [partial, complete]] {
        events.keepLatestRevisions()

        #expect(events.map(\.record.processedTokens) == [complete.record.processedTokens])
        #expect(events.map(\.record.timestamp) == [complete.record.timestamp])
      }
    }
  }

  @Test
  func `exact ties keep the first copy`() {
    let cheap = UsageEvent.stub(.claude, processedTokens: 10, costUSD: 1)
    let costly = UsageEvent.stub(.claude, processedTokens: 10, costUSD: 2)

    for copies in [[cheap, costly], [costly, cheap]] {
      var events = [UsageEvent.stub(.codex, id: 1, processedTokens: 1, costUSD: 0)] + copies
      events.keepLatestRevisions()

      #expect(events.filter { $0.provider == .claude }.map(\.record.cost) == [copies[0].record.cost])
    }
  }

  @Test
  func `merged revisions release the room their duplicates took`() {
    var events = (0..<100_000).map { UsageEvent.stub(.piAgent, id: $0 % 50_000, processedTokens: 1, costUSD: 0) }

    events.keepLatestRevisions()

    #expect(events.count == 50_000)
    #expect(events.capacity < 100_000)
  }

  private func copy(
    tokens: UInt64,
    outputTokens: UInt64,
    metadataCompleteness: UInt8,
    at date: Date = UsageFixture.timestamp,
  ) -> UsageEvent {
    UsageEvent(
      id: UsageEventID(.claude) { $0.combine("message") },
      record: UsageRecord(timestamp: date, processedTokens: tokens, cost: .zero, model: nil),
      revision: UsageEvent.Revision(outputTokens: outputTokens, metadataCompleteness: metadataCompleteness),
    )
  }
}
