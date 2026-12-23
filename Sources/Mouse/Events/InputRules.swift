import Darwin

struct InputRules {
  let settings: MouseSettings
  let lineByLineProcesses: Set<pid_t>

  func step(for notch: WheelNotch, target: pid_t, isOptionHeld: Bool) -> ScrollStep {
    let isLineByLine = lineByLineProcesses.contains(target)
    let swapsStep = isOptionHeld && (isLineByLine || settings.isOptionPrecisionEnabled)
    let scrollsOneLine = isLineByLine != swapsStep
    let lines = scrollsOneLine ? 1 : settings.wheelStep.lines
    return ScrollStep(axis: notch.axis, lines: notch.direction.rawValue * lines, stripsOption: swapsStep)
  }
}

/// directions are the wheel's own, without natural scrolling.
struct WheelNotch {
  enum Axis {
    case vertical
    case horizontal
  }

  enum Direction: Int64 {
    case negative = -1
    case positive = 1
  }

  let axis: Axis
  let direction: Direction
}

extension WheelNotch {
  init?(verticalDelta: Int64, horizontalDelta: Int64, isInvertedFromDevice: Bool) {
    let sign: Int64 = isInvertedFromDevice ? -1 : 1
    switch (sign * verticalDelta.signum(), sign * horizontalDelta.signum()) {
    case (-1, 0): self.init(axis: .vertical, direction: .negative)
    case (1, 0): self.init(axis: .vertical, direction: .positive)
    case (0, -1): self.init(axis: .horizontal, direction: .negative)
    case (0, 1): self.init(axis: .horizontal, direction: .positive)
    default: return nil
    }
  }
}

struct ScrollStep: Equatable {
  let axis: WheelNotch.Axis
  let lines: Int64
  let stripsOption: Bool
}
