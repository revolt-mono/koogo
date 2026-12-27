import ApplicationServices
import Carbon.HIToolbox
import KoogoCore
import os

struct ScrollRewriter {
  func rewrite(_ event: CGEvent, rules: InputRules) -> EventDisposition {
    guard Self.isWheelNotchEvent(event) else {
      return .deliver
    }
    guard
      let notch = WheelNotch(
        verticalDelta: event.getIntegerValueField(.scrollWheelEventDeltaAxis1),
        horizontalDelta: event.getIntegerValueField(.scrollWheelEventDeltaAxis2),
        isInvertedFromDevice: event.getIntegerValueField(.scrollWheelEventIsInvertedFromDevice) != 0,
      )
    else {
      return .drop
    }

    let step = rules.step(
      for: notch,
      target: pid_t(event.getIntegerValueField(.eventTargetUnixProcessID)),
      isOptionHeld: event.flags.contains(.maskAlternate),
    )
    Self.write(step, direction: rules.settings.direction, to: event)
    guard step.stripsOption else {
      return .deliver
    }
    return optionStrip?.strip(event) ?? .drop
  }

  private static let pixelsPerLine: Int64 = 16

  private let optionStrip = OptionStrip()

  private static func isWheelNotchEvent(_ event: CGEvent) -> Bool {
    event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0
      && event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0
      && event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0
      && event.getIntegerValueField(.mouseEventSubtype) == Int64(CGEventMouseSubtype.defaultType.rawValue)
      && event.getIntegerValueField(.tabletEventDeviceID) == 0
  }

  private static func write(_ step: ScrollStep, direction: ScrollDirection, to event: CGEvent) {
    let isInverted = direction == .natural
    let lines = isInverted ? -step.lines : step.lines
    let linesY = step.axis == .vertical ? lines : 0
    let linesX = step.axis == .horizontal ? lines : 0
    event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: linesY)
    event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: linesX)
    event.setIntegerValueField(.scrollWheelEventDeltaAxis3, value: 0)
    event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: Double(linesY))
    event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: Double(linesX))
    event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis3, value: 0)
    event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: linesY * pixelsPerLine)
    event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: linesX * pixelsPerLine)
    event.setIntegerValueField(.scrollWheelEventPointDeltaAxis3, value: 0)
    event.setIntegerValueField(.scrollWheelEventIsInvertedFromDevice, value: isInverted ? 1 : 0)
    event.setIntegerValueField(.scrollWheelEventScrollCount, value: 1)
  }
}

extension CGEventField {
  /// core graphics leaves this field unnamed; appkit reads it as `isDirectionInvertedFromDevice`.
  static let scrollWheelEventIsInvertedFromDevice = CGEventField(rawValue: 137)!
}

/// some terminals ignore a notch's own flags and track option through modifier changes, which reach only the frontmost app.
private struct OptionStrip {
  init?() {
    guard
      let optionReleased = CGEvent(source: nil),
      let optionRestored = CGEvent(source: nil)
    else {
      Logger.mouse.error("couldn't build the option change events; option-held notches drop")
      return nil
    }
    for event in [optionReleased, optionRestored] {
      event.type = .flagsChanged
      // creating a `CGEventSource` for this state deadlocks without a window server.
      event.setIntegerValueField(.eventSourceStateID, value: Int64(CGEventSourceStateID.hidSystemState.rawValue))
    }
    self.optionReleased = optionReleased
    self.optionRestored = optionRestored
  }

  func strip(_ notch: CGEvent) -> EventDisposition {
    let originalFlags = notch.flags
    let strippedFlags = originalFlags.subtracting(Self.allOptionFlags)
    let optionKey = Int64(originalFlags.contains(Self.rightOptionFlag) ? kVK_RightOption : kVK_Option)

    notch.flags = strippedFlags
    optionReleased.flags = strippedFlags
    optionRestored.flags = originalFlags
    optionReleased.timestamp = notch.timestamp
    optionRestored.timestamp = notch.timestamp
    optionReleased.setIntegerValueField(.keyboardEventKeycode, value: optionKey)
    optionRestored.setIntegerValueField(.keyboardEventKeycode, value: optionKey)
    return .deliverBetween(before: optionReleased, after: optionRestored)
  }

  private static let rightOptionFlag = CGEventFlags(rawValue: UInt64(NX_DEVICERALTKEYMASK))
  private static let allOptionFlags: CGEventFlags = [
    .maskAlternate,
    CGEventFlags(rawValue: UInt64(NX_DEVICELALTKEYMASK)),
    rightOptionFlag,
  ]

  private let optionReleased: CGEvent
  private let optionRestored: CGEvent
}
