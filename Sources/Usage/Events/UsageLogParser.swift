import Foundation

/// parses one log from start to end; a value keeps what earlier lines say about later ones.
protocol UsageLogParser: Sendable {
  associatedtype Line: Decodable

  init()

  /// every line that can change the bill contains one of these.
  static var markers: [StaticString] { get }

  /// nil when the line bills nothing.
  mutating func bill(_ line: Line) throws(MalformedUsageRecord) -> UsageEvent?
}

extension UsageLogParser {
  /// decoding dominates a scan, so lines without a marker are skipped as raw bytes.
  mutating func parse(_ line: UnsafeRawBufferPointer) throws(MalformedUsageRecord) -> UsageEvent? {
    guard let base = line.baseAddress, Self.markers.contains(where: { line.contains($0) }) else {
      return nil
    }
    let data = Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: base), count: line.count, deallocator: .none)
    do {
      return try bill(try JSONDecoder.usageLogLine.decode(Line.self, from: data))
    } catch {
      throw MalformedUsageRecord()
    }
  }
}

struct MalformedUsageRecord: Error { }

extension JSONDecoder {
  fileprivate static let usageLogLine = {
    let decoder = JSONDecoder()
    let iso8601 = Date.ISO8601FormatStyle()
    // the built-in iso 8601 strategy rejects fractional seconds.
    decoder.dateDecodingStrategy = .custom { try iso8601.parse(try $0.singleValueContainer().decode(String.self)) }
    return decoder
  }()
}
