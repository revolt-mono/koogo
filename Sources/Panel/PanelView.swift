import AppKit
import BreakReminder
import PanelUI
import QuickActions
import SwiftUI
import Update

package struct PanelView: View {
  package init() { }

  package var body: some View {
    VStack(spacing: Self.toolbarGap) {
      PanelToolbar()
        .padding(.horizontal, PanelLayout.inset)
        .padding(.top, PanelLayout.inset)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { toolbarHeight = $0 }

      PanelPager(maxHeight: (NSScreen.main?.visibleFrame.height ?? .infinity) - toolbarHeight - Self.toolbarGap)
    }
    .frame(width: PanelLayout.width)
    .foregroundStyle(.panelLabel)
    .background {
      LinearGradient(gradient: Self.backdrop, startPoint: .top, endPoint: .bottom)
    }
  }

  private static let toolbarGap: CGFloat = 8

  private static let backdrop = Gradient(
    stops: (0...32).map { step in
      let progress = Double(step) / 32
      let fade = progress * progress
      return .init(color: .black.opacity(0.9 * (1 - fade * fade * (3 - 2 * fade))), location: 0.9 * progress)
    }
  )

  @State private var toolbarHeight: CGFloat = 0
}

private struct PanelToolbar: View {
  var body: some View {
    HStack(spacing: 8) {
      BreakReminderControl()

      Spacer()

      if updateModel.isUpdateAvailable {
        UpdateAvailableButton()
      }

      HStack(spacing: 0) {
        QuickActionsControl()

        SettingsLink {
          Image(systemName: "gearshape")
            .font(.system(size: 11))
            .frame(width: 28, height: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.panel)
        .foregroundStyle(.secondary)
        .accessibilityLabel("Settings")
      }
      .padding(.horizontal, 4)
      .glassEffect(.regular.interactive(), in: .capsule)
    }
    .motionAnimation(.smooth(duration: 0.25), value: updateModel.isUpdateAvailable)
  }

  @Environment(UpdateModel.self) private var updateModel
}
