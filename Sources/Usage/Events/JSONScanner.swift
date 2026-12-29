import Foundation

struct JSONScanner {
  init(_ text: UnsafeRawBufferPointer) {
    position = text.baseAddress!.assumingMemoryBound(to: UInt8.self)
    end = position + text.count
  }

  mutating func peek() throws(MalformedUsageRecord) -> UInt8 {
    while position < end {
      switch position.pointee {
      case UInt8(ascii: " "),
           UInt8(ascii: "\t"),
           UInt8(ascii: "\n"),
           UInt8(ascii: "\r"):
        position += 1
      default:
        return position.pointee
      }
    }
    throw MalformedUsageRecord()
  }

  mutating func expect(_ character: Unicode.Scalar) throws(MalformedUsageRecord) {
    guard try peek() == UInt8(ascii: character) else {
      throw MalformedUsageRecord()
    }
    position += 1
  }

  mutating func expectEnd() throws(MalformedUsageRecord) {
    guard (try? peek()) == nil else {
      throw MalformedUsageRecord()
    }
  }

  mutating func key() throws(MalformedUsageRecord) -> UnsafeRawBufferPointer? {
    guard try peek() != UInt8(ascii: "}") else {
      return nil
    }
    let key = try quoted()
    try expect(":")
    return key
  }

  mutating func skipComma(before closer: Unicode.Scalar) throws(MalformedUsageRecord) {
    if try peek() != UInt8(ascii: closer) {
      try expect(",")
    }
  }

  mutating func string() throws(MalformedUsageRecord) -> String {
    let text = try quoted()
    if !text.contains(UInt8(ascii: "\\")), let string = String(validating: text, as: UTF8.self) {
      return string
    }
    do {
      return try JSONDecoder().decode(String.self, from: Data("\"".utf8) + text + Data("\"".utf8))
    } catch {
      throw MalformedUsageRecord()
    }
  }

  mutating func quoted() throws(MalformedUsageRecord) -> UnsafeRawBufferPointer {
    try expect("\"")
    let start = position
    while let quote = memchr(position, Int32(UInt8(ascii: "\"")), end - position) {
      let text = UnsafeRawBufferPointer(start: start, count: UnsafeRawPointer(start).distance(to: quote))
      position = start + text.count + 1
      let backslashes = text.reversed().prefix { $0 == UInt8(ascii: "\\") }
      if backslashes.count.isMultiple(of: 2) {
        return text
      }
    }
    throw MalformedUsageRecord()
  }

  mutating func number() throws(MalformedUsageRecord) -> String {
    let start = position
    skip("-")
    if !skip("0") {
      try skipDigits()
    }
    if skip(".") {
      try skipDigits()
    }
    if skip("e") || skip("E") {
      _ = skip("+") || skip("-")
      try skipDigits()
    }
    return String(decoding: UnsafeBufferPointer(start: start, count: position - start), as: UTF8.self)
  }

  mutating func skipValue(depth: Int = 0) throws(MalformedUsageRecord) {
    guard depth < 512 else {
      throw MalformedUsageRecord()
    }
    switch try peek() {
    case UInt8(ascii: "\""):
      _ = try quoted()

    case UInt8(ascii: "{"):
      position += 1
      while try key() != nil {
        try skipValue(depth: depth + 1)
        try skipComma(before: "}")
      }
      position += 1

    case UInt8(ascii: "["):
      position += 1
      while try peek() != UInt8(ascii: "]") {
        try skipValue(depth: depth + 1)
        try skipComma(before: "]")
      }
      position += 1

    case UInt8(ascii: "t"):
      try skipLiteral("true")

    case UInt8(ascii: "f"):
      try skipLiteral("false")

    case UInt8(ascii: "n"):
      try skipLiteral("null")

    default:
      _ = try number()
    }
  }

  private let end: UnsafePointer<UInt8>
  private var position: UnsafePointer<UInt8>

  private var current: UInt8? {
    position < end ? position.pointee : nil
  }

  @discardableResult
  private mutating func skip(_ character: Unicode.Scalar) -> Bool {
    guard current == UInt8(ascii: character) else {
      return false
    }
    position += 1
    return true
  }

  private mutating func skipDigits() throws(MalformedUsageRecord) {
    let start = position
    while let byte = current, UInt8(ascii: "0")...UInt8(ascii: "9") ~= byte {
      position += 1
    }
    guard position > start else {
      throw MalformedUsageRecord()
    }
  }

  private mutating func skipLiteral(_ literal: StaticString) throws(MalformedUsageRecord) {
    let count = literal.utf8CodeUnitCount
    guard end - position >= count, memcmp(position, literal.utf8Start, count) == 0 else {
      throw MalformedUsageRecord()
    }
    position += count
  }
}
