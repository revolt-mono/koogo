import Darwin
import Testing

@testable import Mouse

struct InputRulesTests {
  @Test
  func `option swaps between one line and the wheel step and hides option only when it did`() {
    for rules in [rules(isOptionPrecisionEnabled: false), rules(isOptionPrecisionEnabled: true)] {
      #expect(rules.step(for: notch, target: listedApp, isOptionHeld: false) == step(1))
      #expect(rules.step(for: notch, target: listedApp, isOptionHeld: true) == step(3, stripsOption: true))
      #expect(rules.step(for: notch, target: otherApp, isOptionHeld: false) == step(3))
    }
    #expect(rules(isOptionPrecisionEnabled: false).step(for: notch, target: otherApp, isOptionHeld: true) == step(3))
    #expect(
      rules(isOptionPrecisionEnabled: true).step(for: notch, target: otherApp, isOptionHeld: true)
        == step(1, stripsOption: true)
    )
  }

  private let notch = WheelNotch(axis: .vertical, direction: .positive)
  private let listedApp: pid_t = 501
  private let otherApp: pid_t = 502

  private func rules(isOptionPrecisionEnabled: Bool) -> InputRules {
    var settings = MouseSettings()
    settings.isOptionPrecisionEnabled = isOptionPrecisionEnabled
    return InputRules(settings: settings, lineByLineProcesses: [listedApp])
  }

  private func step(_ lines: Int64, stripsOption: Bool = false) -> ScrollStep {
    ScrollStep(axis: .vertical, lines: lines, stripsOption: stripsOption)
  }
}
