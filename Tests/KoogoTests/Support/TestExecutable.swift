import Foundation

enum TestExecutable {
  static func make(in directory: URL, script: String) throws -> URL {
    let executable = directory.appending(path: UUID().uuidString)
    try script.write(to: executable.appendingPathExtension("sh"), atomically: true, encoding: .utf8)
    try FileManager.default.createSymbolicLink(at: executable, withDestinationURL: launcher)
    return executable
  }

  /// macos vets each new executable file at its first launch, one file at a time, so scripts launched together
  /// queue past the deadlines tests assert. every script is sourced through a link to this one launcher instead.
  private static let launcher = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "launcher")
}
