import KoogoCore
import SwiftUI

extension Provider {
  var symbol: Image {
    switch self {
    case .codex:
      Image("OpenAISymbol", bundle: .module)
    case .claude:
      Image("ClaudeSymbol", bundle: .module)
    case .piAgent:
      Image("PiSymbol", bundle: .module)
    }
  }
}
