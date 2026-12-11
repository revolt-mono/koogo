import SwiftUI

/// the charts draw shapes over a series because swift charts and drawing groups incur large offscreen graphics
/// allocations inside the glass panel.
package protocol SeriesShape: Shape where AnimatableData == AnimatableValues {
  var values: [Double] { get set }
  var displayScale: CGFloat { get }
}

extension SeriesShape {
  package var animatableData: AnimatableValues {
    get { AnimatableValues(values) }
    set { values = newValue.values }
  }

  package func pixelSnapped(_ length: CGFloat) -> CGFloat {
    (length * displayScale).rounded() / displayScale
  }
}

package struct AnimatableValues: VectorArithmetic {
  init(_ values: [Double]) {
    self.values = values
  }

  package static let zero = Self([])

  package var magnitudeSquared: Double {
    values.reduce(0) { $0 + $1 * $1 }
  }

  package static func +(lhs: Self, rhs: Self) -> Self {
    combine(lhs, rhs, +)
  }

  package static func -(lhs: Self, rhs: Self) -> Self {
    combine(lhs, rhs, -)
  }

  package mutating func scale(by factor: Double) {
    for index in values.indices {
      values[index] *= factor
    }
  }

  private(set) var values: [Double]

  private static func combine(_ lhs: Self, _ rhs: Self, _ operation: (Double, Double) -> Double) -> Self {
    let count = max(lhs.values.count, rhs.values.count)
    func value(_ side: Self, _ index: Int) -> Double {
      index < side.values.count ? side.values[index] : 0
    }
    return Self((0..<count).map { operation(value(lhs, $0), value(rhs, $0)) })
  }
}
