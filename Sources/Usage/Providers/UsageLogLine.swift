import Foundation

enum UsageLogLine {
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

  private static let decoder = {
    let decoder = JSONDecoder()
    let iso8601 = Date.ISO8601FormatStyle()
    // the built-in iso 8601 strategy rejects fractional seconds.
    decoder.dateDecodingStrategy = .custom { try iso8601.parse(try $0.singleValueContainer().decode(String.self)) }
    return decoder
  }()
}
