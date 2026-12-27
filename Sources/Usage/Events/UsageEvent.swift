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
    case .unpriced:
      nil
    }
  }

  var unpricedModel: ModelID? {
    switch charge {
    case .priced:
      nil
    case .unpriced(let model):
      model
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
    var finished = [UsageEvent]()
    var positions = [UsageEventID: Int](minimumCapacity: count)
    for event in self {
      if let position = positions[event.id] {
        if finished[position].isSuperseded(by: event) {
          finished[position] = event
        }
      } else {
        positions[event.id] = finished.count
        finished.append(event)
      }
    }
    self = finished
  }
}
