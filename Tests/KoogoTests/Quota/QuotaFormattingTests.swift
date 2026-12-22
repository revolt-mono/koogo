import Foundation
import Testing

@testable import Quota

struct QuotaFormattingTests {
  @Test
  func `time remaining includes the next smaller unit`() {
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let cases: [(TimeInterval, String)] = [
      (2 * 86_400 + 6 * 3_600 + 59 * 60, "2d 6h left"),
      (60, "1m left"),
      (59, "Resets soon"),
      (-1, "Resets soon"),
    ]

    for (interval, expected) in cases {
      #expect(now.addingTimeInterval(interval).timeRemaining(from: now) == expected)
    }
  }
}
