import Foundation
import KoogoCore

struct CodexUsageLogParser: UsageLogParser {
  enum Entry {
    case turnContext(model: ModelID?)
    case turnStarted
    case threadSettings(CodexSpeed)
    case tokenUsage(TokenUsageRecord)
  }

  struct TokenUsageRecord {
    let responseID: String
    let timestamp: Date
    let model: ModelID?
    let tokens: CodexTokenUsage
    let totalTokens: UInt64
  }

  static func entry(in line: inout JSONObject) throws(MalformedUsageRecord) -> Entry? {
    switch try line.string("type") {
    case "turn_context":
      var context = try? line.object("payload")
      return .turnContext(model: (try? context?.string("model"))?.nonEmpty.map(ModelID.named))

    case "event_msg":
      guard var event = try line.object("payload") else {
        throw MalformedUsageRecord()
      }
      switch try event.string("type") {
      case "task_started":
        return .turnStarted

      case "thread_settings_applied":
        guard var settings = try event.object("thread_settings") else {
          throw MalformedUsageRecord()
        }
        return .threadSettings(CodexSpeed(serviceTier: try settings.string("service_tier")))

      default:
        return nil
      }

    case "token_usage_record":
      return .tokenUsage(try TokenUsageRecord(&line))

    default:
      return nil
    }
  }

  mutating func bill(_ entry: Entry) throws(MalformedUsageRecord) -> UsageEvent? {
    switch entry {
    case .turnContext(let model):
      contextModel = model
      guard model != nil else {
        throw MalformedUsageRecord()
      }
      return nil

    case .turnStarted:
      turnSpeed = threadSpeed
      return nil

    case .threadSettings(let speed):
      turnSpeed = turnSpeed ?? speed
      threadSpeed = speed
      return nil

    case .tokenUsage(let record):
      guard let model = record.model ?? contextModel else {
        return nil
      }
      return UsageEvent(
        id: UsageEventID { $0.combine(record.responseID) },
        timestamp: record.timestamp,
        processedTokens: record.totalTokens,
        charge: CodexUsagePricing.charge(model: model, speed: turnSpeed ?? .standard, tokens: record.tokens),
      )
    }
  }

  /// codex before 0.174 names the model only in `turn_context`.
  private var contextModel: ModelID?
  /// codex before 0.163 can omit thread settings.
  private var threadSpeed: CodexSpeed?
  private var turnSpeed: CodexSpeed?
}

extension CodexUsageLogParser.TokenUsageRecord {
  fileprivate init(_ line: inout JSONObject) throws(MalformedUsageRecord) {
    guard
      let timestamp = try line.date("timestamp"),
      var payload = try line.object("payload"),
      let responseID = try payload.string("response_id")?.nonEmpty,
      var usage = try payload.object("usage"),
      let input = try usage.unsigned("input_tokens"),
      let cachedInput = try usage.unsigned("cached_input_tokens"),
      let output = try usage.unsigned("output_tokens"),
      let totalTokens = try usage.unsigned("total_tokens"),
      let tokens = CodexTokenUsage(
        input: input,
        cachedInput: cachedInput,
        cacheWrite: try usage.unsigned("cache_write_input_tokens") ?? 0,
        output: output,
      )
    else {
      throw MalformedUsageRecord()
    }
    self.responseID = responseID
    self.timestamp = timestamp
    model = try payload.string("model")?.nonEmpty.map(ModelID.named)
    self.tokens = tokens
    self.totalTokens = totalTokens
  }
}
