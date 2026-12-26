import Foundation
import Testing

@testable import Usage

struct UsageFormattingTests {
  @Test
  func `costs round to cents`() {
    #expect((0.005 as Decimal).formatted(.usd) == "$0.01")
  }

  @Test
  func `tokens use compact notation`() {
    #expect((999 as UInt64).formatted(.compactTokens) == "999")
    #expect((1_500 as UInt64).formatted(.compactTokens) == "1.5K")
  }

  @Test
  func `percentages round to one decimal place`() {
    #expect((1 as Decimal).formatted(.usagePercent) == "100%")
    #expect(Decimal(string: "0.1225")?.formatted(.usagePercent) == "12.3%")
  }
}
