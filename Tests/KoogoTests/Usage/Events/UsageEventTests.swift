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

  @Test(arguments: 0..<50 as Range<UInt64>)
  func `collapsing each log before the batch matches collapsing everything at once`(seed: UInt64) {
    var generator = SeededGenerator(seed: seed)
    let events = (0..<60).map { index in
      copy(
        of: "message-\(Int.random(in: 0..<8, using: &generator))",
        tokens: .random(in: 1...3, using: &generator),
        cost: Picodollars(UInt64(index)),
        outputTokens: .random(in: 0...2, using: &generator),
        metadataCompleteness: .random(in: 0...2, using: &generator),
        at: UsageFixture.timestamp + .random(in: 0..<1_000, using: &generator),
      )
    }

    var atOnce = events
    atOnce.keepLatestRevisions()
    let split = Int.random(in: 0...events.count, using: &generator)
    var logs = [Array(events[..<split]), Array(events[split...])]
    for index in logs.indices {
      logs[index].keepLatestRevisions()
    }
    var batch = logs.shuffled(using: &generator).flatMap { $0 }
    batch.keepLatestRevisions()

    #expect(batch.map(\.record.cost) == atOnce.map(\.record.cost))
    #expect(Set(atOnce.map(\.id)) == Set(events.map(\.id)))
    #expect(atOnce.count == Set(events.map(\.id)).count)
  }

  private func copy(
    of message: String = "message",
    tokens: UInt64,
    cost: Picodollars = .zero,
    outputTokens: UInt64 = 0,
    metadataCompleteness: UInt8 = 0,
    at date: Date = UsageFixture.timestamp,
  ) -> UsageEvent {
    UsageEvent(
      id: UsageEventID { $0.combine(message) },
      record: UsageRecord(timestamp: date, processedTokens: tokens, cost: cost, model: nil),
      revision: UsageEvent.Revision(outputTokens: outputTokens, metadataCompleteness: metadataCompleteness),
    )
  }
}
