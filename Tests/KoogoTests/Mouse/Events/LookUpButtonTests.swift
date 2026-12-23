import ApplicationServices
import Carbon.HIToolbox
import Testing

@testable import Mouse

struct LookUpButtonTests {
  @Test
  func `pressing button 4 presses the look up shortcut and its release is swallowed`() throws {
    let lookUp = try #require(LookUpButton())
    let press = try button(3, .otherMouseDown)
    press.timestamp = 1234

    let (keyDown, keyUp) = try #require(lookUp.remap(press).shortcut)
    #expect([keyDown.type, keyUp.type] == [.keyDown, .keyUp])
    for key in [keyDown, keyUp] {
      #expect(key.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_ANSI_D))
      #expect(key.flags == [.maskCommand, .maskControl])
      #expect(key.timestamp == 1234)
    }
    #expect(lookUp.remap(try button(3, .otherMouseUp)) == .drop)
  }

  @Test(arguments: [2, 4])
  func `other buttons pass through`(number: UInt32) throws {
    let lookUp = try #require(LookUpButton())
    #expect(lookUp.remap(try button(number, .otherMouseDown)) == .deliver)
    #expect(lookUp.remap(try button(number, .otherMouseUp)) == .deliver)
  }

  private func button(_ number: UInt32, _ type: CGEventType) throws -> CGEvent {
    let button = try #require(CGMouseButton(rawValue: number))
    return try #require(
      CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: button)
    )
  }
}

extension EventDisposition {
  fileprivate var shortcut: (CGEvent, CGEvent)? {
    if case .replaceWithShortcut(let keyDown, let keyUp) = self {
      (keyDown, keyUp)
    } else {
      nil
    }
  }
}
