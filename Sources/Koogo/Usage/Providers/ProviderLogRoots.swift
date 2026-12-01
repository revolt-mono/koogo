import Foundation

extension Provider {
  func logRoots(under root: URL) -> [UsageLogRoot] {
    let (directories, format): ([String], UsageLogFormat) =
      switch self {
      case .codex: (["sessions", "archived_sessions"], UsageLogFormat(CodexUsageLogParser.self))
      case .claude: (["projects"], UsageLogFormat(ClaudeUsageLogParser.self))
      case .piAgent: (["sessions"], UsageLogFormat(PiUsageLogParser.self))
      }
    let home = home(under: root)
    return directories.map {
      UsageLogRoot(provider: self, path: home.appending(path: $0, directoryHint: .isDirectory).path, format: format)
    }
  }
}
