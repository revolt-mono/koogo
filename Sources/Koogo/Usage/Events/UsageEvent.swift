import Foundation

/// the logged model identifier, prefixed with `provider/model` for pi.
struct ModelID: RawRepresentable, Hashable, Comparable, Sendable, Encodable, ExpressibleByStringLiteral {
  init(rawValue: String) {
    self.rawValue = rawValue
  }

  init(stringLiteral value: String) {
    rawValue = value
  }

  let rawValue: String

  static func <(lhs: Self, rhs: Self) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

struct UsageRecord: Sendable {
  let timestamp: Date
  let processedTokens: UInt64
  let cost: Picodollars
  /// absent when the log bills usage without a model, such as tool results or compaction.
  let model: ModelID?
}

struct UsageEvent: Sendable {
  init(id: UsageEventID, record: UsageRecord, revision: Revision = .none) {
    self.id = id
    self.record = record
    self.revision = revision
  }

  /// streamed output grows, while rewritten lines can add speed or cache metadata.
  struct Revision: Sendable {
    static let none = Self(outputTokens: 0, metadataCompleteness: 0)

    let outputTokens: UInt64
    let metadataCompleteness: UInt8
  }

  let id: UsageEventID
  let record: UsageRecord
  let revision: Revision

  var provider: Provider {
    id.provider
  }
}

extension [UsageEvent] {
  /// sorts by id and keeps the most complete revision of each event; an exact tie keeps the copy that came first.
  mutating func keepLatestRevisions() {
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
    self = Array(self[..<survivorCount])
  }
}

extension UsageEvent {
  fileprivate func isSuperseded(by other: Self) -> Bool {
    let rank = (other.revision.outputTokens, other.revision.metadataCompleteness, other.record.processedTokens)
    let storedRank = (revision.outputTokens, revision.metadataCompleteness, record.processedTokens)
    return rank == storedRank
      ? other.record.timestamp < record.timestamp
      : rank > storedRank
  }
}
