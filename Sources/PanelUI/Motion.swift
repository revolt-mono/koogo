import SwiftUI

extension View {
  package func motionAnimation(_ animation: Animation?, value: some Equatable) -> some View {
    modifier(MotionAnimation(animation: animation, value: value))
  }
}

private struct MotionAnimation<Value: Equatable>: ViewModifier {
  let animation: Animation?
  let value: Value

  func body(content: Content) -> some View {
    content.animation(reduceMotion ? nil : animation, value: value)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
}
