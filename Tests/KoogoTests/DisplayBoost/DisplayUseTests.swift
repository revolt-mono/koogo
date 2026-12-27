import Testing

@testable import DisplayBoost

struct DisplayUseTests {
  @Test(arguments: [
    (
      DisplayUse(isOnExternalPower: true, hasLitExternalDisplay: true, idleTime: .seconds(599)),
      true,
    ),
    (
      DisplayUse(isOnExternalPower: true, hasLitExternalDisplay: true, idleTime: .seconds(600)),
      false,
    ),
    (
      DisplayUse(isOnExternalPower: false, hasLitExternalDisplay: true, idleTime: .zero),
      false,
    ),
    (
      DisplayUse(isOnExternalPower: true, hasLitExternalDisplay: false, idleTime: .zero),
      false,
    ),
  ])
  func `the gpu is kept active only for a lit external display in use on external power`(
    use: DisplayUse,
    needsBoost: Bool,
  ) {
    #expect(use.needsBoost == needsBoost)
  }
}
