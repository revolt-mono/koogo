import AppKit
import SwiftUI

struct QuickActionsPopoverContent: View {
  let models: QuickActionModels

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Quick Actions")
        .fontWeight(.semibold)

      VStack(spacing: 8) {
        SystemAppearanceRow(model: models.systemAppearance)
        MountedDiskImagesRow(model: models.mountedDiskImages)
        OrphanedAgentProcessesRow(model: models.orphanedAgentProcesses)
        LingeringAppsRow(model: models.lingeringApps)
      }
    }
  }

  private static func plural(_ count: Int, _ noun: String) -> String {
    "\(count) \(noun)\(count == 1 ? "" : "s")"
  }
}

extension QuickActionsPopoverContent {
  private struct SystemAppearanceRow: View {
    let model: QuickActionModel<Void>

    var body: some View {
      QuickActionRow(model: model, systemImage: "circle.lefthalf.filled", copy: Self.copy)
    }

    private static func copy(for phase: QuickActionModel<Void>.Phase) -> QuickActionCopy {
      switch phase {
      case .unscanned,
           .scanning,
           .empty,
           .ready:
        QuickActionCopy(title: "Toggle System Appearance", detail: "Switch macOS light and dark mode")
      case .performing:
        QuickActionCopy(title: "Changing System Appearance", detail: "Waiting for System Events")
      case .scanFailed(let message),
           .performFailed(let message):
        QuickActionCopy(title: "System Appearance Failed", detail: message)
      }
    }
  }

  private struct MountedDiskImagesRow: View {
    let model: QuickActionModel<MountedDiskImages>

    var body: some View {
      QuickActionRow(model: model, systemImage: "eject", copy: Self.copy)
        .onReceive(Self.volumes.publisher(for: NSWorkspace.didMountNotification)) { _ in
          model.refresh()
        }
        .onReceive(Self.volumes.publisher(for: NSWorkspace.didUnmountNotification)) { _ in
          model.refresh()
        }
    }

    private static let volumes = NSWorkspace.shared.notificationCenter

    private static func copy(for phase: QuickActionModel<MountedDiskImages>.Phase) -> QuickActionCopy {
      switch phase {
      case .unscanned,
           .scanning:
        QuickActionCopy(title: "Checking Disk Images", detail: "Looking for visible mounted DMGs")

      case .empty:
        QuickActionCopy(title: "No Mounted DMGs", detail: "Visible disk images appear here")

      case .ready(let diskImages):
        QuickActionCopy(
          title: "Eject \(plural(diskImages.values.count, "Mounted DMG"))",
          detail: diskImages.values.map(\.name).joined(separator: ", "),
        )

      case .performing(let diskImages):
        QuickActionCopy(
          title: "Ejecting \(plural(diskImages.values.count, "DMG"))",
          detail: "Waiting for macOS",
        )

      case .scanFailed(let message):
        QuickActionCopy(title: "Retry Disk Image Scan", detail: message)

      case .performFailed(let message):
        QuickActionCopy(title: "Eject Failed", detail: message)
      }
    }
  }

  private struct OrphanedAgentProcessesRow: View {
    let model: QuickActionModel<OrphanedAgentProcesses>

    var body: some View {
      QuickActionRow(model: model, systemImage: "xmark.octagon", copy: Self.copy)
    }

    private static let agentNames = OrphanedAgentProcess.providers.map { $0.title.lowercased() }
      .formatted(.list(type: .and).locale(.display))

    private static func copy(for phase: QuickActionModel<OrphanedAgentProcesses>.Phase) -> QuickActionCopy {
      switch phase {
      case .unscanned,
           .scanning:
        QuickActionCopy(title: "Checking Agent Processes", detail: "Looking for orphaned \(agentNames)")

      case .empty:
        QuickActionCopy(title: "No Orphaned Agents", detail: "Agent processes left behind appear here")

      case .ready(let processes):
        QuickActionCopy(
          title: "Stop \(plural(processes.values.count, "Orphaned Agent"))",
          detail: processes.summary,
        )

      case .performing(let processes):
        QuickActionCopy(
          title: "Stopping \(plural(processes.values.count, "Agent"))",
          detail: "Waiting for the processes to exit",
        )

      case .scanFailed(let message):
        QuickActionCopy(title: "Retry Agent Process Scan", detail: message)

      case .performFailed(let message):
        QuickActionCopy(title: "Stop Failed", detail: message)
      }
    }
  }

  private struct LingeringAppsRow: View {
    let model: QuickActionModel<LingeringApps>

    var body: some View {
      QuickActionRow(model: model, systemImage: "xmark.app", copy: Self.copy)
    }

    private static func copy(for phase: QuickActionModel<LingeringApps>.Phase) -> QuickActionCopy {
      switch phase {
      case .unscanned,
           .scanning:
        QuickActionCopy(
          title: "Checking Lingering Apps",
          detail: "Looking for quit apps running in the background",
        )

      case .empty:
        QuickActionCopy(
          title: "No Lingering Apps",
          detail: "Quit apps still running in the background appear here",
        )

      case .ready(let apps):
        QuickActionCopy(
          title: "Stop \(plural(apps.values.count, "Lingering App"))",
          detail: apps.summary,
        )

      case .performing(let apps):
        QuickActionCopy(
          title: "Stopping \(plural(apps.values.count, "App"))",
          detail: "Waiting for the processes to exit",
        )

      case .scanFailed(let message):
        QuickActionCopy(title: "Retry Lingering App Scan", detail: message)

      case .performFailed(let message):
        QuickActionCopy(title: "Stop Failed", detail: message)
      }
    }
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
