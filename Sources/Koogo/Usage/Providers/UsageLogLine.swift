import Foundation

enum UsageLogLine {
  /// nil for a line that holds no json object.
  static func decode<Record: Decodable>(
    _: Record.Type,
    from line: UnsafeRawBufferPointer,
  ) throws(MalformedUsageRecord) -> Record? {
    guard let base = line.baseAddress, line.first(where: { $0 > 0x20 }) == UInt8(ascii: "{") else {
      return nil
    }
    let data = Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: base), count: line.count, deallocator: .none)
    do {
      return try decoder.decode(Record.self, from: data)
    } catch {
      throw MalformedUsageRecord()
    }
  }

  /// accepts fractional seconds and numeric zone offsets.
  static func date(iso8601 text: String) -> Date? {
    try? iso8601.parse(text)
  }

  private static let decoder = JSONDecoder()
  private static let iso8601 = Date.ISO8601FormatStyle()
}

extension KeyedDecodingContainer {
  /// nil for an absent key or a value that is no string.
  func kind(forKey key: Key) -> String? {
    try? decode(String.self, forKey: key)
  }
}
