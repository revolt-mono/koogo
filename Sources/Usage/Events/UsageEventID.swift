struct UsageEventID: Hashable, Sendable {
  init(fields: (inout Hasher) -> Void) {
    func digest(salt: UInt8) -> Int {
      var hasher = Hasher()
      hasher.combine(salt)
      fields(&hasher)
      return hasher.finalize()
    }
    high = digest(salt: 0)
    low = digest(salt: 1)
  }

  private let high: Int
  private let low: Int
}
