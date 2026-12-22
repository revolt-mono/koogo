enum CodexSpeed: Sendable {
  case standard
  case fast
  case ultrafast

  init(serviceTier: String?) {
    self =
      switch serviceTier {
      case "priority": .fast
      case "ultrafast": .ultrafast
      default: .standard
      }
  }
}
