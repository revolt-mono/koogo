import Foundation
import KoogoCore

extension Provider {
  func logRoots(under root: URL) -> [UsageLogRoot] {
    let home = home(under: root)
    let (directories, parser): ([String], any UsageLogParser.Type) =
      switch self {
      case .codex: (["sessions", "archived_sessions"], CodexUsageLogParser.self)
      case .claude: (["projects"], ClaudeUsageLogParser.self)
      case .piAgent: (["sessions"], PiUsageLogParser.self)
      }
    return directories.map {
      UsageLogRoot(provider: self, path: home.appending(path: $0, directoryHint: .isDirectory).path, parser: parser)
    }
  }
}
