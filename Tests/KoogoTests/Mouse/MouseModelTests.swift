import Foundation
import Testing

@testable import Mouse

@MainActor
struct MouseModelTests {
  @Test
  func `settings persist across launches including removed presets`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let mouse = MouseModel(defaults: defaults)
    #expect(mouse.settings.lineByLineApps.contains("com.apple.Terminal"))

    mouse.settings.wheelStep = .slow
    mouse.settings.direction = .natural
    mouse.settings.isLookUpEnabled = false
    mouse.settings.removeLineByLineApp("com.apple.Terminal")
    mouse.settings.addLineByLineApps(["com.microsoft.VSCode"])

    let relaunched = MouseModel(defaults: defaults)
    #expect(relaunched.settings == mouse.settings)
    #expect(!relaunched.settings.lineByLineApps.contains("com.apple.Terminal"))
    #expect(relaunched.settings.lineByLineApps.last == "com.microsoft.VSCode")
  }

  @Test
  func `settings keep their stored shape`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let stored: [String: Any] = [
      "isEnabled": false,
      "wheelStep": 0,
      "direction": 1,
      "isOptionPrecisionEnabled": true,
      "lineByLineApps": ["com.apple.Terminal"],
      "isLookUpEnabled": false,
    ]
    defaults.set(
      try PropertyListSerialization.data(fromPropertyList: stored, format: .binary, options: 0),
      forKey: "mouse-settings",
    )

    var expected = MouseSettings(lineByLineApps: ["com.apple.Terminal"])
    expected.wheelStep = .slow
    expected.direction = .natural
    expected.isOptionPrecisionEnabled = true
    expected.isLookUpEnabled = false
    #expect(MouseModel(defaults: defaults).settings == expected)
  }

  private let scratch = Scratch()
}
