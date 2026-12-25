import Foundation
import Testing

@testable import Usage

struct UsageEventTests {
  @Test
  func `more tokens then the earlier time win in either order`() {
    let ladder = [
      copy(tokens: 10),
      copy(tokens: 20),
      copy(tokens: 20, at: UsageFixture.timestamp - 1),
    ]

    for (partial, finished) in zip(ladder, ladder.dropFirst()) {
      for var events in [[finished, partial], [partial, finished]] {
        events.keepFinishedCopies()

        #expect(events.map(\.processedTokens) == [finished.processedTokens])
        #expect(events.map(\.timestamp) == [finished.timestamp])
      }
    }
  }

  @Test
  func `exact ties keep the first copy`() {
    let cheap = copy(tokens: 10, cost: Picodollars(1))
    let costly = copy(tokens: 10, cost: Picodollars(2))

    for copies in [[cheap, costly], [costly, cheap]] {
      var events = copies
      events.keepFinishedCopies()

      #expect(events.map(\.charge) == [copies[0].charge])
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
        at: UsageFixture.timestamp + .random(in: 0..<1_000, using: &generator),
      )
    }

    var atOnce = events
    atOnce.keepFinishedCopies()
    let split = Int.random(in: 0...events.count, using: &generator)
    var logs = [Array(events[..<split]), Array(events[split...])]
    for index in logs.indices {
      logs[index].keepFinishedCopies()
    }
    var batch = logs.shuffled(using: &generator).flatMap { $0 }
    batch.keepFinishedCopies()

    #expect(batch.compactMap(\.record?.cost).sorted() == atOnce.compactMap(\.record?.cost).sorted())
    #expect(Set(atOnce.map(\.id)) == Set(events.map(\.id)))
    #expect(atOnce.count == Set(events.map(\.id)).count)
  }

  private func copy(
    of message: String = "message",
    tokens: UInt64,
    cost: Picodollars = .zero,
    at date: Date = UsageFixture.timestamp,
  ) -> UsageEvent {
    UsageEvent(
      id: UsageEventID { $0.combine(message) },
      timestamp: date,
      processedTokens: tokens,
      charge: .priced(cost, model: nil),
    )
  }
}
