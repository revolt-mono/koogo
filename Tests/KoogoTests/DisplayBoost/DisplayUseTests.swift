import Testing

@testable import DisplayBoost

struct DisplayUseTests {
  @Test(arguments: [
    (
      DisplayUse(isOnExternalPower: true, hasLitExternalDisplay: true, idleTime: .seconds(599)),
      nil,
    ),
    (
      DisplayUse(isOnExternalPower: true, hasLitExternalDisplay: true, idleTime: .seconds(600)),
      .idle,
    ),
    (
      DisplayUse(isOnExternalPower: false, hasLitExternalDisplay: true, idleTime: .zero),
      .noExternalPower,
    ),
    (
      DisplayUse(isOnExternalPower: true, hasLitExternalDisplay: false, idleTime: .zero),
      .noExternalDisplay,
    ),
  ] as [(DisplayUse, DisplayBoostObstacle?)])
  func `the gpu is kept active only for a lit external display in use on external power`(
    use: DisplayUse,
    obstacle: DisplayBoostObstacle?,
  ) {
    #expect(use.obstacle == obstacle)
  }
}
