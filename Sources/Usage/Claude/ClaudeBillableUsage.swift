struct ClaudeTokenUsage: Sendable {
  let input: UInt64
  let cacheRead: UInt64
  let cacheWriteFiveMinute: UInt64
  let cacheWriteOneHour: UInt64
  let output: UInt64

  var processed: UInt64 {
    [input, cacheRead, cacheWriteFiveMinute, cacheWriteOneHour, output].reduce(0) { $0.saturatingAdding($1) }
  }
}

struct ClaudeBillableUsage: Sendable {
  struct Options: OptionSet, Sendable {
    static let fastMode = Self(rawValue: 1 << 0)
    static let usInference = Self(rawValue: 1 << 1)

    let rawValue: UInt8
  }

  let tokens: ClaudeTokenUsage
  let options: Options?
  let webSearchRequests: UInt64
}
