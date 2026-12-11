import Foundation
import KoogoCore
import Observation

@MainActor
@Observable
package final class BreakReminderModel {
  package convenience init(defaults: UserDefaults) {
    self.init(notifications: BreakReminderNotificationCenter(), defaults: defaults, now: { .now })
  }

  init(
    notifications: any BreakReminderNotifications,
    defaults: UserDefaults,
    now: @escaping @MainActor () -> Date,
  ) {
    self.notifications = notifications
    storage = PersistedValue(key: "break-reminder-state", defaults: defaults)
    self.now = now
    let stored = storage.load()
    countdown =
      if let stored, stored.isValid(at: now()) {
        stored
      } else {
        .initial
      }
  }

  package func start() {
    notifications.start()
    Task { await reconcile() }
  }

  private(set) var isBusy = false

  private(set) var issue: BreakReminderIssue?

  private(set) var countdown: BreakReminderCountdown {
    didSet { storage.save(countdown) }
  }

  @discardableResult
  func perform(_ action: BreakReminderCountdown.Action) async -> BreakReminderIssue? {
    await update {
      countdown.change(for: action, at: now())
    }
  }

  /// the notification trigger can lag the countdown deadline after sleep or a clock change.
  func reconcile() async {
    await update {
      switch countdown.status(at: now()) {
      case .paused:
        notifications.cancel()
        return nil

      case .expired:
        return nil

      case .running:
        guard
          await !notifications.hasPendingReminder(),
          case .running(let remaining) = countdown.status(at: now())
        else { return nil }
        return .run(countdown.interval, for: remaining)
      }
    }
  }

  private let notifications: any BreakReminderNotifications
  private let storage: PersistedValue<BreakReminderCountdown>
  private let now: @MainActor () -> Date

  @discardableResult
  private func update(_ next: () async -> BreakReminderCountdown.Change?) async -> BreakReminderIssue? {
    guard !isBusy else { return nil }
    isBusy = true
    defer { isBusy = false }

    guard let change = await next() else { return nil }
    switch change {
    case .run(let interval, let duration):
      do {
        try await notifications.schedule(after: duration)
      } catch {
        notifications.cancel()
        countdown = .paused(interval: interval, remaining: duration)
        issue = error
        return error
      }
      // an authorization prompt must not shorten the countdown.
      countdown = .scheduled(interval: interval, deadline: now().addingTimeInterval(duration))
      issue = nil

    case .pause(let interval, let remaining):
      notifications.cancel()
      countdown = .paused(interval: interval, remaining: remaining)
    }
    return nil
  }
}
