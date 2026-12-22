struct CodexTokenUsage: Sendable {
  init?(input: UInt64, cachedInput: UInt64, cacheWrite: UInt64, output: UInt64, processed: UInt64) {
    guard let cachedAndWritten = cachedInput.checkedAdding(cacheWrite), cachedAndWritten <= input else {
      return nil
    }
    self.input = input
    self.cachedInput = cachedInput
    self.cacheWrite = cacheWrite
    self.output = output
    self.processed = processed
  }

  let input: UInt64
  let cachedInput: UInt64
  let cacheWrite: UInt64
  let output: UInt64
  let processed: UInt64

  var uncachedInput: UInt64 {
    input - cachedInput - cacheWrite
  }
}
