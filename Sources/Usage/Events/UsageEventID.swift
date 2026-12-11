struct UsageEventID: Hashable, Comparable, Sendable {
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

  static func <(lhs: Self, rhs: Self) -> Bool {
    (lhs.high, lhs.low) < (rhs.high, rhs.low)
  }

  private let high: Int
  private let low: Int
}
