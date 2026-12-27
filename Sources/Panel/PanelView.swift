import AppKit
import BreakReminder
import DisplayBoost
import PanelUI
import QuickActions
import SwiftUI
import Update

package struct PanelView: View {
  package init() { }

  package var body: some View {
    // the main screen holds the clicked menu bar when the panel first opens.
    let display = display ?? PanelDisplay(.main)
    let panelScale = display?.scale ?? 1

    VStack(spacing: 8 * panelScale) {
      PanelToolbar()
        .padding(.horizontal, PanelLayout.inset * panelScale)
        .padding(.top, PanelLayout.inset * panelScale)

      PanelPager()
    }
    .environment(\.panelScale, panelScale)
    .frame(width: PanelLayout.width * panelScale)
    .frame(maxHeight: display?.visibleHeight)
    .fixedSize(horizontal: false, vertical: true)
    .foregroundStyle(.panelLabel)
    .background {
      LinearGradient(gradient: Self.backdrop, startPoint: .top, endPoint: .bottom)
    }
    .nativeBackground(panelView)
    .onReceive(
      NotificationCenter.default.publisher(for: NSWindow.didChangeScreenNotification),
      perform: didChangeScreen,
    )
  }

  private static let backdrop = Gradient(
    stops: (0...32).map { step in
      let progress = Double(step) / 32
      let fade = progress * progress
      return .init(color: .black.opacity(0.9 * (1 - fade * fade * (3 - 2 * fade))), location: 0.9 * progress)
    }
  )

  @State private var display: PanelDisplay?
  @State private var panelView = NSView()

  private func didChangeScreen(_ notification: Notification) {
    guard let window = panelView.window, notification.object as? NSWindow === window else { return }
    display = PanelDisplay(window.screen)
  }
}

private struct PanelToolbar: View {
  var body: some View {
    HStack(spacing: 8 * panelScale) {
      BreakReminderControl()

      if displayBoost.isRunning {
        DisplayBoostIndicator()
      }

      Spacer(minLength: 0)

      if updateModel.isUpdateAvailable {
        UpdateAvailableButton()
      }

      HStack(spacing: 0) {
        QuickActionsControl()

        SettingsLink {
          Image(systemName: "gearshape")
            .scaledFont(.system(size: 11))
            .frame(width: 28 * panelScale, height: 24 * panelScale)
            .contentShape(.rect)
        }
        .buttonStyle(.panel)
        .foregroundStyle(.secondary)
        .accessibilityLabel("Settings")
      }
      .padding(.horizontal, 4 * panelScale)
      .glassEffect(.regular.interactive(), in: .capsule)
    }
    .motionAnimation(.smooth(duration: 0.25), value: updateModel.isUpdateAvailable)
    .motionAnimation(.smooth(duration: 0.25), value: displayBoost.isRunning)
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(DisplayBoostModel.self) private var displayBoost
  @Environment(UpdateModel.self) private var updateModel
}
