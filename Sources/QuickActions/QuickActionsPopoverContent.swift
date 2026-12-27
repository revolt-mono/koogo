import AppKit
import Combine
import KoogoCore
import PanelUI
import SwiftUI

struct QuickActionsPopoverContent: View {
  let models: QuickActionModels

  var body: some View {
    VStack(alignment: .leading, spacing: 10 * panelScale) {
      PanelPopoverHeader("Quick Actions")

      Grid(horizontalSpacing: 8 * panelScale, verticalSpacing: 8 * panelScale) {
        GridRow {
          QuickActionTile(
            model: models.systemAppearance,
            title: "Toggle appearance",
            systemImage: "circle.lefthalf.filled",
            empty: "Light or dark mode",
            performing: "Switching…",
            performFailed: "Couldn't switch",
            ready: { .idle("Light or dark mode") },
          )

          QuickActionTile(
            model: models.mountedDiskImages,
            title: "Eject images",
            systemImage: "eject",
            empty: "None mounted",
            performing: "Ejecting…",
            performFailed: "Couldn't eject",
          ) { diskImages in
            .idle(diskImages.values.lazy.map(\.name).joined(separator: ", "), count: diskImages.values.count)
          }
          .onReceive(Self.volumeChanges) { _ in
            models.mountedDiskImages.refresh()
          }
        }

        GridRow {
          QuickActionTile(
            model: models.orphanedAgentProcesses,
            title: "Stop agents",
            systemImage: "apple.terminal",
            empty: "None orphaned",
            performing: "Stopping…",
            performFailed: "Couldn't stop",
          ) { processes in
            .idle(processes.summary, count: processes.values.count)
          }

          QuickActionTile(
            model: models.lingeringApps,
            title: "Stop apps",
            systemImage: "xmark.app",
            empty: "None lingering",
            performing: "Stopping…",
            performFailed: "Couldn't stop",
          ) { apps in
            .idle(
              apps.values.lazy.map(\.name).joined(separator: ", "),
              count: apps.values.count,
              help: apps.summary,
            )
          }
        }
      }
    }
  }

  private static let volumeChanges = {
    let center = NSWorkspace.shared.notificationCenter
    return center.publisher(for: NSWorkspace.didMountNotification)
      .merge(with: center.publisher(for: NSWorkspace.didUnmountNotification))
  }()

  @Environment(\.panelScale) private var panelScale
}

extension LingeringApps {
  fileprivate var summary: String {
    values.lazy.map { app in
      app.remnantNames.isEmpty ? app.name : "\(app.name) (\(app.remnantNames.joined(separator: ", ")))"
    }
    .joined(separator: ", ")
  }
}

extension OrphanedAgentProcesses {
  fileprivate var summary: String {
    Provider.allCases.compactMap { provider in
      let count = values.count { $0.provider == provider }
      return count > 0 ? "\(count) \(provider.title.lowercased())" : nil
    }
    .joined(separator: ", ")
  }
}
