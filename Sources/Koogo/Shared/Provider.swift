import Foundation

enum Provider: String, CaseIterable, Sendable, Codable, CodingKeyRepresentable {
  case codex
  case claude
  case piAgent

  var title: String {
    switch self {
    case .codex: "Codex"
    case .claude: "Claude"
    case .piAgent: "Pi"
    }
  }

  var symbolAsset: String {
    switch self {
    case .codex: "OpenAISymbol"
    case .claude: "ClaudeSymbol"
    case .piAgent: "PiSymbol"
    }
  }

  var quota: QuotaProvider? {
    QuotaProvider.allCases.first { $0.provider == self }
  }

  func home(under root: URL) -> URL {
    let path =
      switch self {
      case .codex: ".codex"
      case .claude: ".claude"
      case .piAgent: ".pi/agent"
      }
    return root.appending(path: path, directoryHint: .isDirectory)
  }
}

enum QuotaProvider: String, CaseIterable, Sendable, Encodable, CodingKeyRepresentable {
  case codex
  case claude

  var provider: Provider {
    switch self {
    case .codex: .codex
    case .claude: .claude
    }
  }
}
