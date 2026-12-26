import Foundation
import KoogoCore

/// speed changes apply only to subsequent turns.
struct CodexUsageLogParser: UsageLogParser {
  static let markers: [StaticString] = [
    #""token_usage_record""#,
    #""turn_context""#,
    #""thread_settings""#,
    #""task_started""#,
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

    case .turnStarted:
      turnSpeed = threadSpeed
      return nil

    case .threadSettings(let speed):
      // codex can log the first settings of a new thread after its first turn starts.
      turnSpeed = turnSpeed ?? speed
      threadSpeed = speed
      return nil

    case .tokenUsage(let timestamp, let payload):
      guard
        let responseID = payload.responseID.nonEmpty,
        let usage = CodexTokenUsage(
          input: payload.usage.inputTokens,
          cachedInput: payload.usage.cachedInputTokens,
          cacheWrite: payload.usage.cacheWriteInputTokens ?? 0,
          output: payload.usage.outputTokens,
        )
      else {
        throw MalformedUsageRecord()
      }
      guard let model = payload.model.map(ModelID.named) ?? contextModel else {
        return nil
      }
      return UsageEvent(
        // forks preserve response ids but change thread ids, ordinals, and timestamps.
        id: UsageEventID { $0.combine(responseID) },
        timestamp: timestamp,
        processedTokens: payload.usage.totalTokens,
        charge: CodexUsagePricing.charge(model: model, speed: turnSpeed ?? .standard, tokens: usage),
      )
    }
  }

  /// codex before 0.174 names the model only in `turn_context`.
  private var contextModel: ModelID?
  /// codex before 0.163 can omit thread settings.
  private var threadSpeed: CodexSpeed?
  private var turnSpeed: CodexSpeed?
}

extension CodexUsageLogParser {
  enum Line: Decodable {
    case turnContext(model: String?)
    case turnStarted
    case threadSettings(CodexSpeed)
    case tokenUsage(timestamp: Date, TokenUsageRecord)
    case other

    init(from decoder: any Decoder) throws {
      let line = try decoder.container(keyedBy: CodingKeys.self)
      switch try line.decode(String.self, forKey: .type) {
      case "turn_context":
        self = .turnContext(model: (try? line.decode(TurnContext.self, forKey: .payload))?.model)

      case "event_msg":
        let event = try line.decode(Event.self, forKey: .payload)
        if event.type == "task_started" {
          self = .turnStarted
        } else if let settings = event.threadSettings {
          self = .threadSettings(CodexSpeed(serviceTier: settings.serviceTier))
        } else {
          self = .other
        }

      case "token_usage_record":
        self = .tokenUsage(
          timestamp: try line.decode(Date.self, forKey: .timestamp),
          try line.decode(TokenUsageRecord.self, forKey: .payload),
        )

      default:
        self = .other
      }
    }

    struct TurnContext: Decodable {
      let model: String?
    }

    struct Event: Decodable {
      let type: String
      let threadSettings: ThreadSettings?

      private enum CodingKeys: String, CodingKey {
        case type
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

      let responseID: String
      let model: String?
      let usage: Usage

      private enum CodingKeys: String, CodingKey {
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
