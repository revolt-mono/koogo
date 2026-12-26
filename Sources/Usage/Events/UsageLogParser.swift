import Foundation

protocol UsageLogParser: Sendable {
  associatedtype Line: Decodable

  init()

  static var markers: [StaticString] { get }

  mutating func bill(_ line: Line) throws(MalformedUsageRecord) -> UsageEvent?
}

extension UsageLogParser {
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
    decoder.dateDecodingStrategy = .iso8601
    return decoder
  }()
}
