import AppKit
import PanelUI
import SwiftUI

struct QuickActionsPopoverContent: View {
  let models: QuickActionModels

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Quick Actions")
        .fontWeight(.semibold)

      VStack(spacing: 8) {
        QuickActionRow(
          model: models.systemAppearance,
          systemImage: "circle.lefthalf.filled",
          copy: QuickActionCopy.systemAppearance,
        )
        QuickActionRow(
          model: models.mountedDiskImages,
          systemImage: "eject",
          copy: QuickActionCopy.mountedDiskImages,
        )
        .onReceive(Self.volumes.publisher(for: NSWorkspace.didMountNotification)) { _ in
          models.mountedDiskImages.refresh()
        }
        .onReceive(Self.volumes.publisher(for: NSWorkspace.didUnmountNotification)) { _ in
          models.mountedDiskImages.refresh()
        }
        QuickActionRow(
          model: models.orphanedAgentProcesses,
          systemImage: "xmark.octagon",
          copy: QuickActionCopy.orphanedAgentProcesses,
        )
        QuickActionRow(
          model: models.lingeringApps,
          systemImage: "xmark.app",
          copy: QuickActionCopy.lingeringApps,
        )
      }
    }
  }

  private static let volumes = NSWorkspace.shared.notificationCenter
}

struct QuickActionCopy {
  let title: String
  let detail: String

  fileprivate static func systemAppearance(_ phase: QuickActionModel<Void>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning,
         .empty,
         .ready:
      Self(title: "Toggle System Appearance", detail: "Switch macOS light and dark mode")
    case .performing:
      Self(title: "Changing System Appearance", detail: "Waiting for System Events")
    case .scanFailed(let message),
         .performFailed(let message):
      Self(title: "System Appearance Failed", detail: message)
    }
  }

  fileprivate static func mountedDiskImages(_ phase: QuickActionModel<MountedDiskImages>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning:
      Self(title: "Checking Disk Images", detail: "Looking for visible mounted DMGs")

    case .empty:
      Self(title: "No Mounted DMGs", detail: "Visible disk images appear here")

    case .ready(let diskImages):
      Self(
        title: "Eject \(plural(diskImages.values.count, "Mounted DMG"))",
        detail: diskImages.values.map(\.name).joined(separator: ", "),
      )

    case .performing(let diskImages):
      Self(
        title: "Ejecting \(plural(diskImages.values.count, "DMG"))",
        detail: "Waiting for macOS",
      )

    case .scanFailed(let message):
      Self(title: "Retry Disk Image Scan", detail: message)

    case .performFailed(let message):
      Self(title: "Eject Failed", detail: message)
    }
  }

  fileprivate static func orphanedAgentProcesses(_ phase: QuickActionModel<OrphanedAgentProcesses>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning:
      Self(title: "Checking Agent Processes", detail: "Looking for orphaned \(agentNames)")

    case .empty:
      Self(title: "No Orphaned Agents", detail: "Agent processes left behind appear here")

    case .ready(let processes):
      Self(
        title: "Stop \(plural(processes.values.count, "Orphaned Agent"))",
        detail: processes.summary,
      )

    case .performing(let processes):
      Self(
        title: "Stopping \(plural(processes.values.count, "Agent"))",
        detail: "Waiting for the processes to exit",
      )

    case .scanFailed(let message):
      Self(title: "Retry Agent Process Scan", detail: message)

    case .performFailed(let message):
      Self(title: "Stop Failed", detail: message)
    }
  }

  fileprivate static func lingeringApps(_ phase: QuickActionModel<LingeringApps>.Phase) -> Self {
    switch phase {
    case .unscanned,
         .scanning:
      Self(
        title: "Checking Lingering Apps",
        detail: "Looking for quit apps running in the background",
      )

    case .empty:
      Self(
        title: "No Lingering Apps",
        detail: "Quit apps still running in the background appear here",
      )

    case .ready(let apps):
      Self(
        title: "Stop \(plural(apps.values.count, "Lingering App"))",
        detail: apps.summary,
      )

    case .performing(let apps):
      Self(
        title: "Stopping \(plural(apps.values.count, "App"))",
        detail: "Waiting for the processes to exit",
      )

    case .scanFailed(let message):
      Self(title: "Retry Lingering App Scan", detail: message)

    case .performFailed(let message):
      Self(title: "Stop Failed", detail: message)
    }
  }

  private static let agentNames = OrphanedAgentProcess.providers.map { $0.title.lowercased() }
    .formatted(.list(type: .and).locale(.display))

  private static func plural(_ count: Int, _ noun: String) -> String {
    "\(count) \(noun)\(count == 1 ? "" : "s")"
  }
}

extension LingeringApps {
  fileprivate var summary: String {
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
