import CoreGraphics
import IOKit.ps

struct DisplayUse {
  let isOnExternalPower: Bool
  let hasLitExternalDisplay: Bool
  let idleTime: Duration

  var needsBoost: Bool {
    isOnExternalPower && hasLitExternalDisplay && idleTime < .seconds(10 * 60)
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
