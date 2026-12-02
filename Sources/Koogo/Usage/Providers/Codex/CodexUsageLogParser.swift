import Foundation

/// codex writes one `token_usage_record` per completed response; the preceding `turn_context` names the model.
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
      model = ModelID(rawValue: name)
      return nil

    case .tokenUsage(let timestamp, let payload):
      guard
        let timestamp = timestamp.flatMap(UsageLogLine.date(iso8601:)),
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
      guard let quote = CodexUsagePricing.quote(model: model, tokens: usage) else {
        return .unpricedModel(model, timestamp: timestamp)
      }
      return .event(
        UsageEvent(
          // codex forks change thread ids, ordinals, and timestamps; each copied record keeps its response id.
          id: UsageEventID(.codex) { $0.combine(responseID) },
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
}

private struct CodexLine: Decodable {
  init(from decoder: any Decoder) throws {
    let line = try decoder.container(keyedBy: CodingKeys.self)
    record =
      switch line.kind(forKey: .type) {
      case "turn_context":
        .turnContext(model: (try? line.decode(TurnContext.self, forKey: .payload))?.model)

      case "token_usage_record":
        .tokenUsage(
          timestamp: try line.decodeIfPresent(String.self, forKey: .timestamp),
          try line.decode(TokenUsageRecord.self, forKey: .payload),
        )

      default:
        nil
      }
  }

  enum Record {
    case turnContext(model: String?)
    case tokenUsage(timestamp: String?, TokenUsageRecord)
  }

  struct TurnContext: Decodable {
    let model: String?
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
    let usage: Usage

    private enum CodingKeys: String, CodingKey {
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

struct CodexTokenUsage: Sendable {
  init?(input: UInt64, cachedInput: UInt64, cacheWrite: UInt64, output: UInt64, processed: UInt64) {
    guard let cachedAndWritten = cachedInput.checkedAdding(cacheWrite), cachedAndWritten <= input else {
      return nil
    }
    self.input = input
    self.cachedInput = cachedInput
    self.cacheWrite = cacheWrite
    self.output = output
    self.processed = processed
  }

  let input: UInt64
  let cachedInput: UInt64
  let cacheWrite: UInt64
  let output: UInt64
  let processed: UInt64

  var uncachedInput: UInt64 {
    input - cachedInput - cacheWrite
  }
}
