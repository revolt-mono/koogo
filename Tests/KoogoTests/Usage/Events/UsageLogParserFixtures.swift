import Foundation
import Testing

@testable import Usage

extension UsageLogParser {
  mutating func parse(_ line: String) throws -> UsageEvent? {
    try Data(line.utf8).withUnsafeBytes { try parse($0) }
  }
}

extension UsageCharge {
  static func priced(usd: String, model: ModelID?) throws -> Self {
    .priced(try #require(Decimal(string: usd).flatMap(Picodollars.init(usd:))), model: model)
  }
}
