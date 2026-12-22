struct ClaudeTokenUsage: Sendable {
  init?(
    input: UInt64,
    cacheRead: UInt64,
    cacheWriteFiveMinute: UInt64,
    cacheWriteOneHour: UInt64,
    output: UInt64,
  ) {
    guard
      let processed = input.checkedAdding(cacheRead)?.checkedAdding(cacheWriteFiveMinute)?
        .checkedAdding(cacheWriteOneHour)?.checkedAdding(output)
    else {
      return nil
    }
    self.input = input
    self.cacheRead = cacheRead
    self.cacheWriteFiveMinute = cacheWriteFiveMinute
    self.cacheWriteOneHour = cacheWriteOneHour
    self.output = output
    self.processed = processed
  }

  let input: UInt64
  let cacheRead: UInt64
  let cacheWriteFiveMinute: UInt64
  let cacheWriteOneHour: UInt64
  let output: UInt64
  let processed: UInt64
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
