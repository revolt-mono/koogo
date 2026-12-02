import Foundation

struct PiUsageLogParser: UsageLogParser {
  func parse(_ line: UnsafeRawBufferPointer) throws(MalformedUsageRecord) -> UsageLineOutcome? {
    guard
      let entry = try UsageLogLine.decode(PiLine.self, from: line)?.entry,
      let billed = try entry.billed(),
      billed.processedTokens > 0 || billed.cost > .zero
    else {
      return nil
    }
    guard let entryID = entry.id else {
      throw MalformedUsageRecord()
    }
    return .event(
      UsageEvent(
        // pi entry ids are eight hex digits unique only within a session; forks copy entries with their timestamps.
        id: UsageEventID(.piAgent) {
          $0.combine(entryID)
          $0.combine(billed.timestamp)
        },
        record: billed,
      )
    )
  }
}

private struct PiLine: Decodable {
  init(from decoder: any Decoder) throws {
    let line = try decoder.container(keyedBy: CodingKeys.self)
    entry =
      switch line.kind(forKey: .type) {
      case "message",
           "compaction",
           "branch_summary",
           "usage": try Entry(from: decoder)
      default: nil
      }
  }

  struct Entry: Decodable {
    let type: String
    let id: String?
    let timestamp: String?
    let message: Message?
    let provider: String?
    let model: String?
    let usage: Usage?

    func billed() throws(MalformedUsageRecord) -> UsageRecord? {
      switch type {
      case "message":
        guard let message else {
          throw MalformedUsageRecord()
        }
        return try message.billed()

      case "usage":
        // usage entries bill model calls outside the conversation, such as cache warming.
        guard let usage, let provider, let model else {
          throw MalformedUsageRecord()
        }
        return try usage.record(
          model: PiModelCatalog.modelID(provider: provider, model: model),
          timestamp: timestamp.flatMap(UsageLogLine.date(iso8601:)),
        )

      default:
        return try usage?.record(model: nil, timestamp: timestamp.flatMap(UsageLogLine.date(iso8601:)))
      }
    }
  }

  struct Message: Decodable {
    let role: String
    let provider: String?
    let model: String?
    let timestamp: UInt64?
    let usage: Usage?

    func billed() throws(MalformedUsageRecord) -> UsageRecord? {
      let billedModel: ModelID?
      switch role {
      case "assistant":
        guard usage != nil else {
          return nil
        }
        guard let provider, let model else {
          throw MalformedUsageRecord()
        }
        billedModel = PiModelCatalog.modelID(provider: provider, model: model)

      case "toolResult":
        billedModel = nil

      default:
        return nil
      }
      let timestamp = timestamp.map { Date(timeIntervalSince1970: TimeInterval($0) / 1_000) }
      return try usage?.record(model: billedModel, timestamp: timestamp)
    }
  }

  struct Usage: Decodable {
    struct Cost: Decodable {
      let total: Decimal
    }

    let totalTokens: UInt64
    let cost: Cost

    func record(model: ModelID?, timestamp: Date?) throws(MalformedUsageRecord) -> UsageRecord {
      guard let timestamp, let cost = Picodollars(usd: cost.total) else {
        throw MalformedUsageRecord()
      }
      return UsageRecord(timestamp: timestamp, processedTokens: totalTokens, cost: cost, model: model)
    }
  }

  let entry: Entry?

  private enum CodingKeys: CodingKey {
    case type
  }
}
