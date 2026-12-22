import ApplicationServices
import Testing

@testable import Mouse

struct LookUpButtonTests {
  /// pressing button 4 would post a real look up shortcut to the session, so only its release is exercised.
  @Test
  func `only button 4 is swallowed`() throws {
    let lookUp = try #require(LookUpButton())

    for (number, expected) in [(2, .deliver), (3, .drop), (4, .deliver)] as [(UInt32, EventDisposition)] {
      let button = try #require(CGMouseButton(rawValue: number))
      let release = try #require(
        CGEvent(
          mouseEventSource: nil,
          mouseType: .otherMouseUp,
          mouseCursorPosition: .zero,
          mouseButton: button,
        )
      )
      #expect(lookUp.remap(release) == expected, "core graphics button \(number)")
    }
  }
}
