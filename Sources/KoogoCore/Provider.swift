import Foundation

package enum Provider: String, CaseIterable, Sendable, Codable, CodingKeyRepresentable {
  case codex
  case claude
  case piAgent

  package var title: String {
    switch self {
    case .codex:
      "Codex"
    case .claude:
      "Claude"
    case .piAgent:
      "Pi"
    }
  }

  package var quota: QuotaProvider? {
    QuotaProvider.allCases.first { $0.provider == self }
  }

  package func home(under root: URL) -> URL {
    let path =
      switch self {
      case .codex:
        ".codex"
      case .claude:
        ".claude"
      case .piAgent:
        ".pi/agent"
      }
    return root.appending(path: path, directoryHint: .isDirectory)
  }
}

package enum QuotaProvider: String, CaseIterable, Sendable, Encodable, CodingKeyRepresentable {
  case codex
  case claude

  package var provider: Provider {
    switch self {
    case .codex:
      .codex
    case .claude:
      .claude
    }
  }
}
