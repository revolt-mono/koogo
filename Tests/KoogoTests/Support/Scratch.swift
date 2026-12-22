import Foundation
import Testing

final class Scratch {
  deinit {
    for directory in directories {
      try? FileManager.default.removeItem(at: directory)
    }
    for suiteName in defaultsSuiteNames {
      UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }
  }

  func makeTemporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
      .appending(path: UUID().uuidString, directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    directories.append(directory)
    return directory
  }

  func makeIsolatedDefaults() throws -> UserDefaults {
    let suiteName = "KoogoTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaultsSuiteNames.append(suiteName)
    return defaults
  }

  private var directories = [URL]()
  private var defaultsSuiteNames = [String]()
}
