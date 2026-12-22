import Foundation
import PanelUI

extension Date {
  func timeRemaining(from now: Date) -> String {
    let remaining = Duration.seconds(timeIntervalSince(now))
    guard remaining >= .seconds(60) else {
      return "Resets soon"
    }
    return "\(remaining.formatted(.displayUnits(allowed: [.days, .hours, .minutes]))) left"
  }
}

extension ProviderUpstreamAccess.Denial {
  var message: String {
    switch self {
    case .restrictedRegion: "Provider access paused in this region."
    case .unknownRegion: "Provider access paused. Region unknown."
    }
  }
}
