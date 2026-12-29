protocol UsageLogParser: Sendable {
  associatedtype Entry = UsageEvent

  init()

  static func entry(in line: inout JSONObject) throws(MalformedUsageRecord) -> Entry?

  mutating func bill(_ entry: Entry) throws(MalformedUsageRecord) -> UsageEvent?
}

extension UsageLogParser {
  mutating func parse(_ text: UnsafeRawBufferPointer) throws(MalformedUsageRecord) -> UsageEvent? {
    guard !text.isEmpty else {
      return nil
    }
    var line = try JSONObject(text)
    guard let entry = try Self.entry(in: &line) else {
      return nil
    }
    try line.expectComplete()
    return try bill(entry)
  }
}

extension UsageLogParser where Entry == UsageEvent {
  func bill(_ entry: UsageEvent) -> UsageEvent? {
    entry
  }
}

struct MalformedUsageRecord: Error { }
