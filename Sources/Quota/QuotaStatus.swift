package enum QuotaStatus: Equatable, Sendable {
  case unread
  case reading(last: QuotaReading?)
  case read(QuotaReading, since: ContinuousClock.Instant)

  package var isAwaitingFirstReading: Bool {
    latest == nil
  }

  package var plan: String? {
    latest?.snapshot?.plan
  }

  var latest: QuotaReading? {
    switch self {
    case .unread:
      nil
    case .reading(let last):
      last
    case .read(let reading, _):
      reading
    }
  }

  var isBusy: Bool {
    if case .reading = self {
      true
    } else {
      false
    }
  }

  mutating func beginReading() -> Bool {
    guard !isBusy else { return false }
    self = .reading(last: latest)
    return true
  }

  func isDue(at instant: ContinuousClock.Instant) -> Bool {
    guard case .read(let reading, let readAt) = self else {
      return !isBusy
    }
    let cooldown: Duration =
      switch reading {
      case .available:
        .seconds(60)
      case .unavailable(.noPlan):
        .seconds(24 * 60 * 60)
      case .unavailable,
           .paused:
        .zero
      }
    return instant >= readAt + cooldown
  }
}
