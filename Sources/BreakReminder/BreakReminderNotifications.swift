import Foundation

@MainActor
protocol BreakReminderNotifications {
  func start()
  func schedule(after duration: TimeInterval) async throws(BreakReminderIssue)
  func hasPendingReminder() async -> Bool
  func cancel()
}

enum BreakReminderIssue: Error {
  case notificationsDeclined
  /// macos prompts only once, so only system settings can allow notifications after a denial.
  case notificationsBlocked
  case schedulingFailed
}
