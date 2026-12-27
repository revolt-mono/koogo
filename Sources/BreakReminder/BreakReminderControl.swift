import PanelUI
import SwiftUI

package struct BreakReminderControl: View {
  package init() { }

  package var body: some View {
    ZStack {
      let status = reminderModel.countdown.status(at: .now)
      if isOnScreen, case .running = status {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
          button(status: reminderModel.countdown.status(at: timeline.date))
        }
      } else {
        button(status: status)
      }
    }
    .onAppear {
      isOnScreen = true
    }
    .onDisappear {
      isOnScreen = false
    }
    .task {
      await reminderModel.reconcile()
    }
  }

  private static let notificationsPane = URL(
    string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
  )!

  @Environment(BreakReminderModel.self) private var reminderModel
  @Environment(\.openURL) private var openURL
  @State private var isOnScreen = false

  private func button(status: BreakReminderStatus) -> some View {
    BreakReminderButton(status: status, issue: reminderModel.issue, perform: perform)
  }

  private func perform(_ action: BreakReminderCountdown.Action) {
    Task {
      if await reminderModel.perform(action) == .notificationsBlocked {
        openURL(Self.notificationsPane)
      }
    }
  }
}

private struct BreakReminderButton: View {
  let status: BreakReminderStatus
  let issue: BreakReminderIssue?
  let perform: (BreakReminderCountdown.Action) -> Void

  var body: some View {
    let appearance = appearance
    let timeText = status.timeText

    Button {
      perform(.toggle)
    } label: {
      HStack(spacing: 6 * panelScale) {
        Image(systemName: appearance.systemImage)
          .scaledFont(.system(size: 7, weight: .semibold))
          .frame(width: 6 * panelScale)

        Text(timeText)
          .scaledFont(.panelCaption)
          .monospacedDigit()
      }
      .panelToolbarCapsule()
    }
    .buttonStyle(.panel)
    .foregroundStyle(appearance.color)
    .tooltip(appearance.help)
    .accessibilityLabel(appearance.label)
    .accessibilityValue(timeText)
    .accessibilityAction(named: "Restart Timer") {
      perform(.restart)
    }
    .contextMenu {
      Button("Restart Timer") {
        perform(.restart)
      }
    }
  }

  private struct Appearance {
    let systemImage: String
    let color: Color
    let label: String
    let help: String
  }

  @Environment(\.panelScale) private var panelScale

  private var appearance: Appearance {
    switch status {
    case .running:
      Appearance(
        systemImage: "pause.fill",
        color: .primary,
        label: "Break reminder running",
        help: "Click to pause. Right-click to restart.",
      )

    case .paused:
      Appearance(
        systemImage: "play.fill",
        color: issue == nil ? .secondary : .panelOrange,
        label: "Break reminder paused",
        help: issue?.explanation ?? "Click to resume. Right-click to restart.",
      )

    case .expired:
      Appearance(
        systemImage: "figure.walk",
        color: .panelOrange,
        label: "Break reminder finished",
        help: "Click to start a new reminder.",
      )
    }
  }
}

extension BreakReminderStatus {
  var timeText: String {
    let remaining: TimeInterval =
      switch self {
      case .running(let value),
           .paused(let value):
        value
      case .expired:
        0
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
