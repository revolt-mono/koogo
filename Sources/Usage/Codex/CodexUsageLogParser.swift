import Foundation
import KoogoCore

/// codex writes one `token_usage_record` per completed response.
/// thread settings name the speed for later turns; a running turn keeps the speed it started with.
struct CodexUsageLogParser: UsageLogParser {
  static let markers: [StaticString] = [
    #""token_usage_record""#,
    #""turn_context""#,
    #""thread_settings""#,
  ]

  mutating func bill(_ line: Line) throws(MalformedUsageRecord) -> UsageEvent? {
    switch line {
    case .other:
      return nil

    case .turnContext(let name):
      contextModel = name?.nonEmpty.map(ModelID.named)
      guard contextModel != nil else {
        throw MalformedUsageRecord()
      }
      return nil

    case .threadSettings(let speed):
      threadSpeed = speed
      return nil

    case .tokenUsage(let timestamp, let payload):
      // the first turn logs its settings after `turn_context`, so its speed is known only at the first response.
      if turnID != payload.turnID {
        turnID = payload.turnID
        turnSpeed = threadSpeed
      }
      guard
        let responseID = payload.responseID.nonEmpty,
        let usage = CodexTokenUsage(
          input: payload.usage.inputTokens,
          cachedInput: payload.usage.cachedInputTokens,
          cacheWrite: payload.usage.cacheWriteInputTokens ?? 0,
          output: payload.usage.outputTokens,
          processed: payload.usage.totalTokens,
        )
      else {
        throw MalformedUsageRecord()
      }
      guard let model = payload.model.map(ModelID.named) ?? contextModel else {
        return nil
      }
      return UsageEvent(
        // codex forks change thread ids, ordinals, and timestamps; each copied record keeps its response id.
        id: UsageEventID { $0.combine(responseID) },
        timestamp: timestamp,
        processedTokens: usage.processed,
        charge: CodexUsagePricing.charge(model: model, speed: turnSpeed, tokens: usage),
      )
    }
  }

  /// codex before 0.174 names the model only in `turn_context`.
  private var contextModel: ModelID?
  /// codex before 0.163 can omit thread settings; that usage counts as standard.
  private var threadSpeed = CodexSpeed.standard
  private var turnID: String?
  private var turnSpeed = CodexSpeed.standard
}

extension CodexUsageLogParser {
  enum Line: Decodable {
    case turnContext(model: String?)
    case threadSettings(CodexSpeed)
    case tokenUsage(timestamp: Date, TokenUsageRecord)
    case other

    init(from decoder: any Decoder) throws {
      let line = try decoder.container(keyedBy: CodingKeys.self)
      self =
        switch try line.decode(String.self, forKey: .type) {
        case "turn_context":
          .turnContext(model: (try? line.decode(TurnContext.self, forKey: .payload))?.model)

        case "event_msg":
          try line.decode(Event.self, forKey: .payload).threadSettings.map {
            .threadSettings(CodexSpeed(serviceTier: $0.serviceTier))
          } ?? .other

        case "token_usage_record":
          .tokenUsage(
            timestamp: try line.decode(Date.self, forKey: .timestamp),
            try line.decode(TokenUsageRecord.self, forKey: .payload),
          )

        default:
          .other
        }
    }

    struct TurnContext: Decodable {
      let model: String?
    }

    struct Event: Decodable {
      let threadSettings: ThreadSettings?

      private enum CodingKeys: String, CodingKey {
        case threadSettings = "thread_settings"
      }
    }

    struct ThreadSettings: Decodable {
      let serviceTier: String?

      private enum CodingKeys: String, CodingKey {
        case serviceTier = "service_tier"
      }
    }

    struct TokenUsageRecord: Decodable {
      struct Usage: Decodable {
        let inputTokens: UInt64
        let cachedInputTokens: UInt64
        let cacheWriteInputTokens: UInt64?
        let outputTokens: UInt64
        let totalTokens: UInt64

        private enum CodingKeys: String, CodingKey {
          case inputTokens = "input_tokens"
          case cachedInputTokens = "cached_input_tokens"
          case cacheWriteInputTokens = "cache_write_input_tokens"
          case outputTokens = "output_tokens"
          case totalTokens = "total_tokens"
        }
      }

      let turnID: String
      let responseID: String
      let model: String?
      let usage: Usage

      private enum CodingKeys: String, CodingKey {
        case turnID = "turn_id"
        case responseID = "response_id"
        case model
        case usage
      }
    }

    private enum CodingKeys: CodingKey {
      case type
      case timestamp
      case payload
    }
  }
}
