import Foundation
import Testing

final class Scratch {
  deinit {
    for directory in directories {
      try? FileManager.default.removeItem(at: directory)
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
    let suitePath = try makeTemporaryDirectory().appending(path: "Defaults").path
    return try #require(UserDefaults(suiteName: suitePath))
  }

  private var directories = [URL]()
}

extension UserDefaults {
  func setPropertyList(_ propertyList: Any, forKey key: String) throws {
    set(try PropertyListSerialization.data(fromPropertyList: propertyList, format: .binary, options: 0), forKey: key)
  }
}
