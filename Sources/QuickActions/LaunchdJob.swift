import Darwin
import Subprocess

struct LaunchdJob: Sendable {
  let label: String

  /// a job that has never run has no coalition.
  let coalition: UInt64?

  static func loaded(_ label: String) async throws -> LaunchdJob {
    let description = try await run(
      .path("/bin/launchctl"),
      arguments: ["print", target(label)],
      output: .string(limit: 1_048_576),
      error: .discarded,
    ).standardOutput
    let coalition = description.firstMatch(of: /jetsam coalition = \{\s*ID = (\d+)/)
    return LaunchdJob(label: label, coalition: coalition.flatMap { UInt64($0.1) })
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
