enum CodexSpeed: Sendable {
  case standard
  case flex
  case fast
  case ultrafast

  init(serviceTier: String?) {
    self =
      switch serviceTier {
      case "flex":
        .flex
      case "priority":
        .fast
      case "ultrafast":
        .ultrafast
      default:
        .standard
      }
  }
}
