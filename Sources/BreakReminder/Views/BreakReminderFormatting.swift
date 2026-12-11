import Foundation
import PanelUI

extension BreakReminderStatus {
  var timeText: String {
    let remaining: TimeInterval =
      switch self {
      case .running(let value),
           .paused(let value): value
      case .expired: 0
      }

    let whole = Duration.seconds(ceil(remaining))
    let pattern: Duration.TimeFormatStyle.Pattern =
      if whole >= .seconds(3_600) {
        .hourMinuteSecond
      } else {
        .minuteSecond(padMinuteToLength: 2)
      }
    return whole.formatted(Duration.TimeFormatStyle(pattern: pattern).locale(.display))
  }
}

extension BreakReminderIssue {
  var explanation: String {
    switch self {
    case .notificationsDeclined,
         .notificationsBlocked:
      "Notifications are off. Allow them in System Settings, then resume the reminder."
    case .schedulingFailed:
      "Koogo couldn't schedule the notification. Resume the reminder to try again."
    }
  }
}
