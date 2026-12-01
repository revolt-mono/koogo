protocol QuotaSource: Sendable {
  func load() async -> QuotaReading
}

extension QuotaReading {
  init(_ failure: ToolFailure) {
    self =
      switch failure {
      case .upstreamDenied(let reason): .paused(reason)
      case .notFound: .unavailable(.binaryNotFound)
      case .timedOut: .unavailable(.timedOut)
      case .closed,
           .rpc: .unavailable(.sessionFailed)
      case .invalidMessage: .unavailable(.invalidMessage)
      }
  }
}

struct QuotaSources: Sendable {
  static var production: Self {
    QuotaSources(codex: CodexQuotaSource(), claude: ClaudeQuotaSource())
  }

  let codex: any CodexQuotaResetSource
  let claude: any QuotaSource

  subscript(provider: QuotaProvider) -> any QuotaSource {
    switch provider {
    case .codex: codex
    case .claude: claude
    }
  }

  func loadAll() async -> EnumMap<QuotaProvider, QuotaReading> {
    async let codex = codex.load()
    async let claude = claude.load()
    let readings = await (codex: codex, claude: claude)
    return EnumMap { provider in
      switch provider {
      case .codex: readings.codex
      case .claude: readings.claude
      }
    }
  }
}
