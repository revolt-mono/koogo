import Darwin
import Subprocess

struct LaunchdJob: Sendable {
  init(label: String, description: String) {
    self.label = label
    coalition = description.firstMatch(of: /jetsam coalition = \{\s*ID = (\d+)/).flatMap { UInt64($0.1) }
  }

  let label: String

  /// a job that has never run has no coalition.
  let coalition: UInt64?

  /// launch services can still list a job that launchd has already unloaded.
  static func loaded(_ label: String) async throws -> LaunchdJob? {
    let result = try await run(
      .path("/bin/launchctl"),
      arguments: ["print", target(label)],
      output: .string(limit: 1_048_576),
      error: .discarded,
    )
    guard result.terminationStatus.isSuccess else { return nil }
    return LaunchdJob(label: label, description: result.standardOutput)
  }

  func remove() async throws {
    _ = try await run(
      .path("/bin/launchctl"),
      arguments: ["bootout", Self.target(label)],
      output: .discarded,
      error: .discarded,
    )
  }

  private static func target(_ label: String) -> String {
    "gui/\(getuid())/\(label)"
  }
}
