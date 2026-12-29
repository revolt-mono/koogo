import Foundation
import Testing

@testable import Usage

struct UTCTimestampTests {
  @Test(arguments: 0..<500 as Range<UInt64>)
  func `timestamps match foundation`(seed: UInt64) throws {
    var generator = SeededGenerator(seed: seed)
    let date = Date(timeIntervalSince1970: .random(in: 0..<4_102_444_800, using: &generator))
    let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    let text = date.formatted(format)

    let parsed = try #require(parse(text))

    try #expect(abs(parsed.timeIntervalSince(format.parse(text))) < 1e-6, "\(text)")
  }

  @Test
  func `leap days follow the gregorian calendar`() {
    #expect(parse("2000-02-29T00:00:00.000Z") == Date(timeIntervalSince1970: 951_782_400))
    #expect(parse("2100-03-01T00:00:00.000Z") == Date(timeIntervalSince1970: 4_107_542_400))
  }

  @Test(arguments: [
    "",
    "2026-08-25T12:00:00Z",
    "2026-08-25T12:00:00.000+08:00",
    "2026-08-25 12:00:00.000Z",
    "2026-08-2xT12:00:00.000Z",
    "2026-13-25T12:00:00.000Z",
    "2026-08-25T24:00:00.000Z",
  ])
  func `other shapes are rejected`(text: String) {
    #expect(parse(text) == nil)
  }

  private func parse(_ text: String) -> Date? {
    Data(text.utf8).withUnsafeBytes { Date(utcTimestamp: $0) }
  }
}
