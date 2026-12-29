import Foundation

struct JSONObject {
  init(_ text: UnsafeRawBufferPointer) throws(MalformedUsageRecord) {
    try self.init(JSONScanner(text))
  }

  private init(_ scanner: JSONScanner) throws(MalformedUsageRecord) {
    self.scanner = scanner
    try self.scanner.expect("{")
    firstMember = self.scanner
  }

  mutating func string(_ name: StaticString) throws(MalformedUsageRecord) -> String? {
    try read(name) { scanner throws(MalformedUsageRecord) in try scanner.string() }
  }

  mutating func unsigned(_ name: StaticString) throws(MalformedUsageRecord) -> UInt64? {
    try read(name) { scanner throws(MalformedUsageRecord) in UInt64(try scanner.number()) }
  }

  mutating func decimal(_ name: StaticString) throws(MalformedUsageRecord) -> Decimal? {
    try read(name) { scanner throws(MalformedUsageRecord) in Decimal(string: try scanner.number()) }
  }

  mutating func date(_ name: StaticString) throws(MalformedUsageRecord) -> Date? {
    try read(name) { scanner throws(MalformedUsageRecord) in Date(utcTimestamp: try scanner.quoted()) }
  }

  mutating func object(_ name: StaticString) throws(MalformedUsageRecord) -> JSONObject? {
    guard try seek(name) else {
      return nil
    }
    return try JSONObject(scanner)
  }

  func expectComplete() throws(MalformedUsageRecord) {
    var rest = self
    try rest.leaveValue()
    while try rest.scanner.key() != nil {
      try rest.skipMember()
    }
    try rest.scanner.expect("}")
    try rest.scanner.expectEnd()
  }

  private let firstMember: JSONScanner
  private var scanner: JSONScanner
  private var isAtValue = false

  private mutating func read<Value>(
    _ name: StaticString,
    _ parse: (inout JSONScanner) throws(MalformedUsageRecord) -> Value?,
  ) throws(MalformedUsageRecord) -> Value? {
    guard try seek(name) else {
      return nil
    }
    guard let value = try parse(&scanner) else {
      throw MalformedUsageRecord()
    }
    isAtValue = false
    try scanner.skipComma(before: "}")
    return value
  }

  private mutating func seek(_ name: StaticString) throws(MalformedUsageRecord) -> Bool {
    try leaveValue()
    for start in [scanner, firstMember] {
      scanner = start
      while let key = try scanner.key() {
        guard key.count == name.utf8CodeUnitCount, memcmp(key.baseAddress, name.utf8Start, key.count) == 0 else {
          try skipMember()
          continue
        }
        guard try scanner.peek() != UInt8(ascii: "n") else {
          try skipMember()
          return false
        }
        isAtValue = true
        return true
      }
    }
    return false
  }

  private mutating func leaveValue() throws(MalformedUsageRecord) {
    if isAtValue {
      isAtValue = false
      try skipMember()
    }
  }

  private mutating func skipMember() throws(MalformedUsageRecord) {
    try scanner.skipValue()
    try scanner.skipComma(before: "}")
  }
}
