import Foundation

enum TestExecutable {
  static func make(in directory: URL, script: String) throws -> URL {
    let executable = directory.appending(path: UUID().uuidString)
    try script.write(to: executable.appendingPathExtension("sh"), atomically: true, encoding: .utf8)
    try FileManager.default.createSymbolicLink(at: executable, withDestinationURL: launcher)
    return executable
  }

  /// macos serializes first-launch checks for new executables, delaying parallel tests.
  private static let launcher = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "launcher")
}
