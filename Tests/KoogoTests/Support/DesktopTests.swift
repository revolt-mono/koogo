import Foundation
import Testing

extension Trait where Self == ConditionTrait {
  static var desktopOnly: Self {
    .enabled(
      if: ProcessInfo.processInfo.environment["KOOGO_DESKTOP_TESTS"] == "1",
      "Left out of ci; run with KOOGO_DESKTOP_TESTS=1.",
    )
  }
}
