import AppKit
import PanelUI
import SwiftUI

struct QuickActionsPopoverContent: View {
  let models: QuickActionModels

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      PanelPopoverHeader("Quick Actions")

      Grid(horizontalSpacing: 8, verticalSpacing: 8) {
        GridRow {
          QuickActionTile(
            model: models.systemAppearance,
            title: "Toggle appearance",
            systemImage: "circle.lefthalf.filled",
            status: QuickActionStatus.systemAppearance,
          )

          QuickActionTile(
            model: models.mountedDiskImages,
            title: "Eject images",
            systemImage: "eject",
            status: QuickActionStatus.mountedDiskImages,
          )
          .onReceive(Self.volumes.publisher(for: NSWorkspace.didMountNotification)) { _ in
            models.mountedDiskImages.refresh()
          }
          .onReceive(Self.volumes.publisher(for: NSWorkspace.didUnmountNotification)) { _ in
            models.mountedDiskImages.refresh()
          }
        }

        GridRow {
          QuickActionTile(
            model: models.orphanedAgentProcesses,
            title: "Stop agents",
            systemImage: "apple.terminal",
            status: QuickActionStatus.orphanedAgentProcesses,
          )

          QuickActionTile(
            model: models.lingeringApps,
            title: "Stop apps",
            systemImage: "xmark.app",
            status: QuickActionStatus.lingeringApps,
          )
        }
      }
    }
  }

  private static let volumes = NSWorkspace.shared.notificationCenter
}

extension QuickActionStatus {
  fileprivate static func systemAppearance(_ phase: QuickActionModel<Void>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning,
         .empty,
         .ready: Self(detail: "Light or dark mode")
    case .performing: .busy("Switching…")
    case .scanFailed(let message): .scanFailed(message)
    case .performFailed(let message): .performFailed("Couldn't switch", message: message)
    }
  }

  fileprivate static func mountedDiskImages(_ phase: QuickActionModel<MountedDiskImages>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning: .busy("Scanning…")

    case .empty: Self(detail: "None mounted")

    case .ready(let diskImages):
      Self(
        detail: diskImages.values.lazy.map(\.name).joined(separator: ", "),
        badge: .count(diskImages.values.count),
      )

    case .performing: .busy("Ejecting…")

    case .scanFailed(let message): .scanFailed(message)

    case .performFailed(let message): .performFailed("Couldn't eject", message: message)
    }
  }

  fileprivate static func orphanedAgentProcesses(_ phase: QuickActionModel<OrphanedAgentProcesses>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning: .busy("Scanning…")
    case .empty: Self(detail: "None orphaned")
    case .ready(let processes): Self(detail: processes.summary, badge: .count(processes.values.count))
    case .performing: .busy("Stopping…")
    case .scanFailed(let message): .scanFailed(message)
    case .performFailed(let message): .performFailed("Couldn't stop", message: message)
    }
  }

  fileprivate static func lingeringApps(_ phase: QuickActionModel<LingeringApps>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning: .busy("Scanning…")

    case .empty: Self(detail: "None lingering")

    case .ready(let apps):
      Self(
        detail: apps.values.lazy.map(\.name).joined(separator: ", "),
        badge: .count(apps.values.count),
        help: apps.processSummary,
      )

    case .performing: .busy("Stopping…")

    case .scanFailed(let message): .scanFailed(message)

    case .performFailed(let message): .performFailed("Couldn't stop", message: message)
    }
  }
}

extension LingeringApps {
  fileprivate var processSummary: String {
    values.lazy.map { app in
      "\(app.name) (\(Set(app.processes.map(\.name)).sorted().joined(separator: ", ")))"
    }
    .joined(separator: ", ")
  }
}

extension OrphanedAgentProcesses {
  fileprivate var summary: String {
    OrphanedAgentProcess.providers.compactMap { provider in
      let count = values.count { $0.provider == provider }
      return count > 0 ? "\(count) \(provider.title.lowercased())" : nil
    }
    .joined(separator: ", ")
  }
}
