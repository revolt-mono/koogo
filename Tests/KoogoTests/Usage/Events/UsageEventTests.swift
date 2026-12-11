import Foundation
import Testing

@testable import Usage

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
    let cheap = copy(tokens: 10, cost: Picodollars(1))
    let costly = copy(tokens: 10, cost: Picodollars(2))

    for copies in [[cheap, costly], [costly, cheap]] {
      var events = copies
      events.keepLatestRevisions()

      #expect(events.map(\.record.cost) == [copies[0].record.cost])
    }
  }

  private func copy(
    tokens: UInt64,
    cost: Picodollars = .zero,
    outputTokens: UInt64 = 0,
    metadataCompleteness: UInt8 = 0,
    at date: Date = UsageFixture.timestamp,
  ) -> UsageEvent {
    UsageEvent(
      id: UsageEventID { $0.combine("message") },
      record: UsageRecord(timestamp: date, processedTokens: tokens, cost: cost, model: nil),
      revision: UsageEvent.Revision(outputTokens: outputTokens, metadataCompleteness: metadataCompleteness),
    )
  }
}
