import CoreGraphics
import Testing

extension CGEvent {
  static func wheel(
    verticalDelta: Int32 = 0,
    horizontalDelta: Int32 = 0,
    units: CGScrollEventUnit = .line,
  ) throws -> CGEvent {
    let event = try #require(
      CGEvent(
        scrollWheelEvent2Source: nil,
        units: units,
        wheelCount: 2,
        wheel1: verticalDelta,
        wheel2: horizontalDelta,
        wheel3: 0,
      )
    )
    // new events inherit the modifiers held on the keyboard.
    event.flags = []
    return event
  }
}
