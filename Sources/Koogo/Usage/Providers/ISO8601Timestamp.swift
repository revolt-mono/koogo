import Foundation

extension UsageTimestamp {
  init?(iso8601 text: some Collection<UInt8>) {
    guard let date = String(validating: text, as: UTF8.self).flatMap({ try? Self.iso8601.parse($0) }) else {
      return nil
    }
    self.init(date)
  }

  private static let iso8601 = Date.ISO8601FormatStyle()
}

extension JSONValue {
  func iso8601() throws(MalformedUsageRecord) -> UsageTimestamp? {
    try text().flatMap(UsageTimestamp.init(iso8601:))
  }
}
