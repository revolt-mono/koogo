import CoreGraphics
import IOKit.ps

enum DisplayBoostObstacle {
  case noExternalDisplay
  case noExternalPower
  case idle
}

struct DisplayUse {
  let isOnExternalPower: Bool
  let hasLitExternalDisplay: Bool
  let idleTime: Duration

  var obstacle: DisplayBoostObstacle? {
    if !hasLitExternalDisplay {
      .noExternalDisplay
    } else if !isOnExternalPower {
      .noExternalPower
    } else if idleTime >= .seconds(10 * 60) {
      .idle
    } else {
      nil
    }
  }

  static func current() -> DisplayUse {
    var displays = [CGDirectDisplayID](repeating: 0, count: 16)
    var displayCount: UInt32 = 0
    CGGetOnlineDisplayList(UInt32(displays.count), &displays, &displayCount)
    let powerSource = IOPSGetProvidingPowerSourceType(nil).takeUnretainedValue() as String
    return DisplayUse(
      isOnExternalPower: powerSource == kIOPMACPowerKey,
      hasLitExternalDisplay: displays.prefix(Int(displayCount)).contains {
        CGDisplayIsBuiltin($0) == 0 && CGDisplayIsAsleep($0) == 0
      },
      idleTime: .seconds(
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
      ),
    )
  }

  /// `kCGAnyInputEventType` is a macro that swift doesn't import.
  private static let anyInput = CGEventType(rawValue: ~0)!
}
