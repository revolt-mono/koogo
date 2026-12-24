import AppKit
import Combine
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
          ) { phase in
            let detail = "Light or dark mode"
            return QuickActionStatus(
              phase,
              empty: detail,
              performing: "Switching…",
              performFailed: "Couldn't switch",
              ready: { .idle(detail) },
            )
          }

          QuickActionTile(
            model: models.mountedDiskImages,
            title: "Eject images",
            systemImage: "eject",
          ) { phase in
            QuickActionStatus(
              phase,
              empty: "None mounted",
              performing: "Ejecting…",
              performFailed: "Couldn't eject",
            ) { diskImages in
              .idle(diskImages.values.lazy.map(\.name).joined(separator: ", "), count: diskImages.values.count)
            }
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
          ) { phase in
            QuickActionStatus(
              phase,
              empty: "None orphaned",
              performing: "Stopping…",
              performFailed: "Couldn't stop",
            ) { processes in
              .idle(processes.summary, count: processes.values.count)
            }
          }

          QuickActionTile(
            model: models.lingeringApps,
            title: "Stop apps",
            systemImage: "xmark.app",
          ) { phase in
            QuickActionStatus(
              phase,
              empty: "None lingering",
              performing: "Stopping…",
              performFailed: "Couldn't stop",
            ) { apps in
              .idle(
                apps.values.lazy.map(\.name).joined(separator: ", "),
                count: apps.values.count,
                help: apps.processSummary,
              )
            }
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

extension QuickActionStatus {
  fileprivate init<Targets>(
    _ phase: QuickActionModel<Targets>.Phase,
    empty: String,
    performing: String,
    performFailed: String,
    ready: (Targets) -> Self,
  ) {
    self =
      switch phase {
      case .unscanned,
           .scanning: .busy("Scanning…")
      case .empty: .idle(empty)
      case .ready(let targets): ready(targets)
      case .performing: .busy(performing)
      case .scanFailed(let message): .failed("Couldn't scan", help: "\(message) Click to retry.")
      case .performFailed(let message): .failed(performFailed, help: "\(message) Click to clear.")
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
