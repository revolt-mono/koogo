/// control-scoped, so an action started in the popover keeps its phase for the next opening.
@MainActor
struct QuickActionModels {
  let systemAppearance = QuickActionModel(perform: SystemAppearance.toggle)
  let mountedDiskImages = QuickActionModel(scan: MountedDiskImages.mounted) { try await $0.eject() }
  let orphanedAgentProcesses = QuickActionModel(scan: OrphanedAgentProcesses.running) { try $0.forceTerminate() }
  let lingeringApps = QuickActionModel(scan: LingeringApps.running) { try await $0.forceTerminate() }
}
