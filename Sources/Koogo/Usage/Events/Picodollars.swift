import Foundation

struct Picodollars: Comparable, Sendable, Encodable {
  init(_ rawValue: UInt64) {
    self.rawValue = rawValue
  }

  init(nanodollars: UInt64) {
    self = Self(1_000) * nanodollars
  }

  /// nonnegative us dollars, rounded half up to whole picodollars.
  init?(usd: Decimal) {
    var scaled = usd * Decimal(sign: .plus, exponent: 12, significand: 1)
    var rounded = Decimal()
    NSDecimalRound(&rounded, &scaled, 0, .plain)
    guard usd >= 0, let picodollars = UInt64(rounded.description) else {
      return nil
    }
    self.init(picodollars)
  }

  static let zero = Self(0)

  let rawValue: UInt64

  var usd: Decimal {
    Decimal(sign: .plus, exponent: -12, significand: Decimal(rawValue))
  }

  static func <(lhs: Self, rhs: Self) -> Bool {
    lhs.rawValue < rhs.rawValue
  }

  static func +(lhs: Self, rhs: Self) -> Self {
    Self(lhs.rawValue.saturatingAdding(rhs.rawValue))
  }

  static func +=(lhs: inout Self, rhs: Self) {
    lhs = lhs + rhs
  }

  static func *(price: Self, count: UInt64) -> Self {
    let (product, overflow) = price.rawValue.multipliedReportingOverflow(by: count)
    return Self(overflow ? .max : product)
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(usd)
  }

  func scaled(by numerator: UInt64, over denominator: UInt64) -> Self {
    let product = rawValue.multipliedFullWidth(by: numerator)
    guard product.high < denominator else {
      return Self(.max)
    }
    return Self(denominator.dividingFullWidth(product).quotient)
  }
}
