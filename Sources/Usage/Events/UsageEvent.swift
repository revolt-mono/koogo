import Foundation

struct UsageRecord: Sendable {
  let timestamp: Date
  let processedTokens: UInt64
  let cost: Picodollars
  let model: ModelID?
}

enum UsageCharge: Equatable, Sendable {
  case priced(Picodollars, model: ModelID?)
  case unpriced(ModelID)
}

struct UsageEvent: Sendable {
  let id: UsageEventID
  let timestamp: Date
  let processedTokens: UInt64
  let charge: UsageCharge

  var record: UsageRecord? {
    switch charge {
    case .priced(let cost, let model):
      UsageRecord(timestamp: timestamp, processedTokens: processedTokens, cost: cost, model: model)
    case .unpriced: nil
    }
  }

  var unpricedModel: ModelID? {
    switch charge {
    case .priced: nil
    case .unpriced(let model): model
    }
  }

  fileprivate func isSuperseded(by other: Self) -> Bool {
    if processedTokens == other.processedTokens {
      return other.timestamp < timestamp
    }
    return processedTokens < other.processedTokens
  }
}

extension [UsageEvent] {
  mutating func keepFinishedCopies() {
    sort { $0.id < $1.id }
    var survivorCount = 0
    for position in indices {
      if survivorCount > 0, self[survivorCount - 1].id == self[position].id {
        if self[survivorCount - 1].isSuperseded(by: self[position]) {
          self[survivorCount - 1] = self[position]
        }
      } else {
        self[survivorCount] = self[position]
        survivorCount += 1
      }
    }
    removeSubrange(survivorCount...)
  }
}
