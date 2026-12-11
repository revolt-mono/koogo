import Foundation

@testable import BreakReminder

@MainActor
final class BreakReminderTestNotifications: BreakReminderNotifications {
  var beforeOperation: (() async -> Void)?
  var schedulingIssue: BreakReminderIssue?
  var scheduledDurations = [TimeInterval]()
  var isReminderPending = false

  func start() { }

  func schedule(after duration: TimeInterval) async throws(BreakReminderIssue) {
    await beforeOperation?()
    if let schedulingIssue {
      throw schedulingIssue
    }
    scheduledDurations.append(duration)
    isReminderPending = true
  }

  func hasPendingReminder() async -> Bool {
    await beforeOperation?()
    return isReminderPending
  }

  func cancel() {
    isReminderPending = false
  }
}
