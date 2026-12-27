import Foundation
import KoogoCore

struct UsageModelNames: Sendable {
  init(providers: [Provider], under root: URL) {
    piCatalog = providers.contains(.piAgent) ? PiModelCatalog(home: Provider.piAgent.home(under: root)) : nil
  }

  func name(of model: ModelID, billedBy provider: Provider) -> String {
    let name: String? =
      switch provider {
      case .codex:
        CodexUsagePricing.displayName(of: model)
      case .claude:
        ClaudeUsagePricing.displayName(of: model)
      case .piAgent:
        piCatalog?.name(of: model)
      }
    return name ?? model.name
  }

  private let piCatalog: PiModelCatalog?
}
