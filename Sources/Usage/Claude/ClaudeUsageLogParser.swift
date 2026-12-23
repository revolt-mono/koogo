import Foundation
import KoogoCore

struct ClaudeUsageLogParser: UsageLogParser {
  /// every billed reply has a request id, which most synthetic replies lack.
  static let markers: [StaticString] = [#""requestId""#]

  func bill(_ line: Line) throws(MalformedUsageRecord) -> UsageEvent? {
    guard line.type == "assistant", let message = line.message, let logged = message.usage else {
      return nil
    }
    let usage = try logged.billable()
    // claude logs synthetic replies such as api errors with zero usage.
    guard usage.tokens.processed > 0 || usage.webSearchRequests > 0 else {
      return nil
    }
    guard
      let messageID = message.id?.nonEmpty,
      let requestID = line.requestID?.nonEmpty,
      let model = message.model?.nonEmpty.map(ModelID.named),
      let timestamp = line.timestamp
    else {
      throw MalformedUsageRecord()
    }
    return UsageEvent(
      id: UsageEventID {
        $0.combine(messageID)
        $0.combine(requestID)
      },
      timestamp: timestamp,
      processedTokens: usage.tokens.processed,
      charge: ClaudeUsagePricing.charge(model: model, usage: usage),
    )
  }
}

extension ClaudeUsageLogParser {
  struct Line: Decodable {
    struct Message: Decodable {
      let id: String?
      let model: String?
      let usage: Usage?
    }

    struct Usage: Decodable {
      struct CacheCreation: Decodable {
        let fiveMinuteInputTokens: UInt64?
        let oneHourInputTokens: UInt64?

        private enum CodingKeys: String, CodingKey {
          case fiveMinuteInputTokens = "ephemeral_5m_input_tokens"
          case oneHourInputTokens = "ephemeral_1h_input_tokens"
        }
      }

      struct ServerToolUse: Decodable {
        let webSearchRequests: UInt64?

        private enum CodingKeys: String, CodingKey {
          case webSearchRequests = "web_search_requests"
        }
      }

      let inputTokens: UInt64
      let outputTokens: UInt64
      let cacheReadInputTokens: UInt64?
      let cacheCreationInputTokens: UInt64?
      let cacheCreation: CacheCreation?
      let speed: String?
      let inferenceGeo: String?
      let serverToolUse: ServerToolUse?

      func billable() throws(MalformedUsageRecord) -> ClaudeBillableUsage {
        let written = cacheCreationInputTokens ?? 0
        let oneHour = cacheCreation?.oneHourInputTokens ?? 0
        let fiveMinute = cacheCreation.map { $0.fiveMinuteInputTokens ?? 0 } ?? written
        guard
          fiveMinute.checkedAdding(oneHour) == written,
          let tokens = ClaudeTokenUsage(
            input: inputTokens,
            cacheRead: cacheReadInputTokens ?? 0,
            cacheWriteFiveMinute: fiveMinute,
            cacheWriteOneHour: oneHour,
            output: outputTokens,
          )
        else {
          throw MalformedUsageRecord()
        }
        let region: ClaudeBillableUsage.Options = inferenceGeo == "us" ? .usInference : []
        let options: ClaudeBillableUsage.Options? =
          switch speed {
          case nil,
               "standard": region
          case "fast": region.union(.fastMode)
          default: nil
          }
        return ClaudeBillableUsage(
          tokens: tokens,
          options: options,
          webSearchRequests: serverToolUse?.webSearchRequests ?? 0,
        )
      }

      private enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
        case cacheReadInputTokens = "cache_read_input_tokens"
        case cacheCreationInputTokens = "cache_creation_input_tokens"
        case cacheCreation = "cache_creation"
        case speed
        case inferenceGeo = "inference_geo"
        case serverToolUse = "server_tool_use"
      }
    }

    let type: String
    let timestamp: Date?
    let requestID: String?
    let message: Message?

    private enum CodingKeys: String, CodingKey {
      case type
      case timestamp
      case requestID = "requestId"
      case message
    }
  }
}
