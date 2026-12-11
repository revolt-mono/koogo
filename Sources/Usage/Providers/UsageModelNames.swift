import Foundation
import KoogoCore

struct UsageModelNames: Sendable {
  init(providers: [Provider], under root: URL) {
    piCatalog = PiModelCatalog(home: providers.contains(.piAgent) ? Provider.piAgent.home(under: root) : nil)
  }

  func name(of model: ModelID, billedBy provider: Provider) -> String {
    let name: String? =
      switch provider {
      case .codex: CodexUsagePricing.displayName(of: model)
      case .claude: ClaudeUsagePricing.displayName(of: model)
      case .piAgent: piCatalog.name(of: model)
      }
    return name ?? model.rawValue
  }

  private let piCatalog: PiModelCatalog
}
