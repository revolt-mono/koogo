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

  private let scratch = Scratch()
}
