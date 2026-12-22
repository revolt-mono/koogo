import Foundation
import KoogoCore

/// codex writes one `token_usage_record` per completed response; the preceding `turn_context` names the model.
/// thread settings name the speed for later turns; a running turn keeps the speed it started with.
struct CodexUsageLogParser: UsageLogParser {
  mutating func parse(_ line: UnsafeRawBufferPointer) throws(MalformedUsageRecord) -> UsageLineOutcome? {
    switch try UsageLogLine.decode(CodexLine.self, from: line)?.record {
    case nil:
      return nil

    case .turnContext(let name):
      model = nil
      guard let name = name?.nonEmpty else {
        throw MalformedUsageRecord()
      }
      model = .named(name)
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
      guard let model else {
        return nil
      }
      guard let quote = CodexUsagePricing.quote(model: model, speed: turnSpeed, tokens: usage) else {
        return .unpricedModel(model, timestamp: timestamp)
      }
      return .event(
        UsageEvent(
          // codex forks change thread ids, ordinals, and timestamps; each copied record keeps its response id.
          id: UsageEventID { $0.combine(responseID) },
          record: UsageRecord(
            timestamp: timestamp,
            processedTokens: usage.processed,
            cost: quote.cost,
            model: quote.model,
          ),
        )
      )
    }
  }

  private var model: ModelID?
  /// codex before 0.163 can omit thread settings; that usage counts as standard.
  private var threadSpeed = CodexSpeed.standard
  private var turnID: String?
  private var turnSpeed = CodexSpeed.standard
}

private struct CodexLine: Decodable {
  init(from decoder: any Decoder) throws {
    let line = try decoder.container(keyedBy: CodingKeys.self)
    record =
      switch try? line.decode(String.self, forKey: .type) {
      case "turn_context":
        .turnContext(model: (try? line.decode(TurnContext.self, forKey: .payload))?.model)

      case "event_msg":
        try line.decode(Event.self, forKey: .payload).threadSettings.map {
          .threadSettings(CodexSpeed(serviceTier: $0.serviceTier))
        }

      case "token_usage_record":
        .tokenUsage(
          timestamp: try line.decode(Date.self, forKey: .timestamp),
          try line.decode(TokenUsageRecord.self, forKey: .payload),
        )

      default:
        nil
      }
  }

  enum Record {
    case turnContext(model: String?)
    case threadSettings(CodexSpeed)
    case tokenUsage(timestamp: Date, TokenUsageRecord)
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
    let usage: Usage

    private enum CodingKeys: String, CodingKey {
      case turnID = "turn_id"
      case responseID = "response_id"
      case usage
    }
  }

  let record: Record?

  private enum CodingKeys: CodingKey {
    case type
    case timestamp
    case payload
  }
}
