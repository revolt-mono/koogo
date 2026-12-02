import Foundation

struct ClaudeUsageLogParser: UsageLogParser {
  func parse(_ line: UnsafeRawBufferPointer) throws(MalformedUsageRecord) -> UsageLineOutcome? {
    guard
      let reply = try UsageLogLine.decode(ClaudeLine.self, from: line)?.reply,
      let message = reply.message,
      let logged = message.usage
    else {
      return nil
    }
    let usage = try logged.billable()
    // claude logs synthetic replies such as api errors with zero usage and often no request id.
    guard usage.tokens.processed > 0 || usage.webSearchRequests > 0 else {
      return nil
    }
    guard
      let messageID = message.id?.nonEmpty,
      let requestID = reply.requestID?.nonEmpty,
      let model = message.model?.nonEmpty.map(ModelID.init(rawValue:)),
      let timestamp = reply.timestamp.flatMap(UsageLogLine.date(iso8601:))
    else {
      throw MalformedUsageRecord()
    }
    guard let quote = ClaudeUsagePricing.quote(model: model, usage: usage) else {
      return .unpricedModel(model, timestamp: timestamp)
    }

    return .event(
      UsageEvent(
        id: UsageEventID(.claude) {
          $0.combine(messageID)
          $0.combine(requestID)
        },
        record: UsageRecord(
          timestamp: timestamp,
          processedTokens: usage.tokens.processed,
          cost: quote.cost,
          model: quote.model,
        ),
        revision: UsageEvent.Revision(
          outputTokens: usage.tokens.output,
          metadataCompleteness: (logged.speed == nil ? 0 : 1) + (logged.cacheCreation == nil ? 0 : 1),
        ),
      )
    )
  }
}

struct ClaudeTokenUsage: Sendable {
  init?(
    input: UInt64,
    cacheRead: UInt64,
    cacheCreation: CacheCreation,
    output: UInt64,
  ) {
    guard let processed = cacheCreation.tokens?.checkedAdding(input)?.checkedAdding(cacheRead)?.checkedAdding(output)
    else {
      return nil
    }
    self.input = input
    self.cacheRead = cacheRead
    self.cacheCreation = cacheCreation
    self.output = output
    self.processed = processed
  }

  enum CacheCreation: Sendable {
    case aggregate(UInt64)
    case byDuration(fiveMinute: UInt64, oneHour: UInt64)

    var tokens: UInt64? {
      switch self {
      case .aggregate(let tokens): tokens
      case .byDuration(let fiveMinute, let oneHour): fiveMinute.checkedAdding(oneHour)
      }
    }
  }

  let input: UInt64
  let cacheRead: UInt64
  let cacheCreation: CacheCreation
  let output: UInt64
  let processed: UInt64
}

struct ClaudeBillableUsage: Sendable {
  struct Options: OptionSet, Sendable {
    static let fastMode = Self(rawValue: 1 << 0)
    static let usInference = Self(rawValue: 1 << 1)

    let rawValue: UInt8
  }

  let tokens: ClaudeTokenUsage
  let options: Options?
  let webSearchRequests: UInt64
}

private struct ClaudeLine: Decodable {
  init(from decoder: any Decoder) throws {
    let line = try decoder.container(keyedBy: CodingKeys.self)
    reply = line.kind(forKey: .type) == "assistant" ? try Reply(from: decoder) : nil
  }

  struct Reply: Decodable {
    let timestamp: String?
    let requestID: String?
    let message: Message?

    private enum CodingKeys: String, CodingKey {
      case timestamp
      case requestID = "requestId"
      case message
    }
  }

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
      let total = cacheCreationInputTokens ?? 0
      let written: ClaudeTokenUsage.CacheCreation =
        if let cacheCreation {
          .byDuration(
            fiveMinute: cacheCreation.fiveMinuteInputTokens ?? 0,
            oneHour: cacheCreation.oneHourInputTokens ?? 0,
          )
        } else {
          .aggregate(total)
        }
      guard
        written.tokens == total,
        let tokens = ClaudeTokenUsage(
          input: inputTokens,
          cacheRead: cacheReadInputTokens ?? 0,
          cacheCreation: written,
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

  let reply: Reply?

  private enum CodingKeys: CodingKey {
    case type
  }
}
