import Foundation

struct PiUsageLogParser: UsageLogParser {
  static let markers: [StaticString] = [#""usage""#]

  func bill(_ line: Line) -> UsageEvent? {
    guard let billed = line.billed, billed.processedTokens > 0 || billed.cost > .zero else {
      return nil
    }
    return UsageEvent(
      // pi entry ids are eight hex digits unique only within a session; forks copy entries with their timestamps.
      id: UsageEventID {
        $0.combine(line.id)
        $0.combine(billed.timestamp)
      },
      timestamp: billed.timestamp,
      processedTokens: billed.processedTokens,
      charge: .priced(billed.cost, model: billed.model),
    )
  }
}

extension PiUsageLogParser {
  struct Line: Decodable {
    init(from decoder: any Decoder) throws {
      let entry = try decoder.container(keyedBy: CodingKeys.self)
      id = try entry.decode(String.self, forKey: .id)
      billed =
        switch try entry.decode(String.self, forKey: .type) {
        case "message":
          try entry.decode(Message.self, forKey: .message).billed()

        case "usage":
          // usage entries bill model calls outside the conversation, such as cache warming.
          try entry.decode(Usage.self, forKey: .usage).record(
            model: Self.route(
              provider: try entry.decode(String.self, forKey: .provider),
              model: try entry.decode(String.self, forKey: .model),
            ),
            at: try entry.decode(Date.self, forKey: .timestamp),
          )

        case "compaction",
             "branch_summary":
          try entry.decodeIfPresent(Usage.self, forKey: .usage)?
            .record(model: nil, at: try entry.decode(Date.self, forKey: .timestamp))

        default:
          nil
        }
    }

    struct Message: Decodable {
      let role: String
      let provider: String?
      let model: String?
      let timestamp: UInt64?
      let usage: Usage?

      func billed() throws -> UsageRecord? {
        guard let usage else {
          return nil
        }
        let billedModel: ModelID?
        switch role {
        case "assistant":
          guard let provider, let model else {
            throw MalformedUsageRecord()
          }
          billedModel = Line.route(provider: provider, model: model)

        case "toolResult":
          billedModel = nil

        default:
          return nil
        }
        guard let timestamp else {
          throw MalformedUsageRecord()
        }
        return try usage.record(model: billedModel, at: Date(timeIntervalSince1970: TimeInterval(timestamp) / 1_000))
      }
    }

    struct Usage: Decodable {
      struct Cost: Decodable {
        let total: Decimal
      }

      let totalTokens: UInt64
      let cost: Cost

      func record(model: ModelID?, at timestamp: Date) throws -> UsageRecord {
        guard let cost = Picodollars(usd: cost.total) else {
          throw MalformedUsageRecord()
        }
        return UsageRecord(timestamp: timestamp, processedTokens: totalTokens, cost: cost, model: model)
      }
    }

    let id: String
    let billed: UsageRecord?

    static func route(provider: String, model: String) -> ModelID? {
      provider.isEmpty || model.isEmpty ? nil : .routed(provider: provider, model: model)
    }

    private enum CodingKeys: CodingKey {
      case type
      case id
      case timestamp
      case message
      case provider
      case model
      case usage
    }
  }
}
