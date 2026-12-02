import Foundation

extension JSONValue {
  func iso8601() throws(MalformedUsageRecord) -> Date? {
    guard let text = try text() else {
      return nil
    }
    return String(validating: text, as: UTF8.self).flatMap { try? Self.iso8601.parse($0) }
  }

  private static let iso8601 = Date.ISO8601FormatStyle()
}
