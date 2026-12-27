import Foundation
import KoogoCore

extension Provider {
  var logParser: any UsageLogParser.Type {
    switch self {
    case .codex:
      CodexUsageLogParser.self
    case .claude:
      ClaudeUsageLogParser.self
    case .piAgent:
      PiUsageLogParser.self
    }
  }

  func logRoots(under root: URL) -> [UsageLogRoot] {
    let home = home(under: root)
    let directories =
      switch self {
      case .codex:
        ["sessions", "archived_sessions"]
      case .claude:
        ["projects"]
      case .piAgent:
        ["sessions"]
      }
    return directories.map {
      UsageLogRoot(provider: self, path: home.appending(path: $0, directoryHint: .isDirectory).path)
    }
  }
}
