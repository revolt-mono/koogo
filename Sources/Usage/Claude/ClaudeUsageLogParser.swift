import KoogoCore

struct ClaudeUsageLogParser: UsageLogParser {
  static func entry(in line: inout JSONObject) throws(MalformedUsageRecord) -> UsageEvent? {
    guard try line.string("type") == "assistant", var message = try line.object("message") else {
      return nil
    }
    let model = try message.string("model")
    guard
      model != "<synthetic>",
      var loggedUsage = try message.object("usage"),
      let requestID = try line.string("requestId")
    else {
      return nil
    }
    let usage = try ClaudeBillableUsage(&loggedUsage)
    guard usage.tokens.processed > 0 || usage.webSearchRequests > 0 else {
      return nil
    }
    guard
      let requestID = requestID.nonEmpty,
      let messageID = try message.string("id")?.nonEmpty,
      let model = model?.nonEmpty.map(ModelID.named),
      let timestamp = try line.date("timestamp")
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

extension ClaudeBillableUsage {
  fileprivate init(_ usage: inout JSONObject) throws(MalformedUsageRecord) {
    guard let input = try usage.unsigned("input_tokens"), let output = try usage.unsigned("output_tokens") else {
      throw MalformedUsageRecord()
    }
    let written = try usage.unsigned("cache_creation_input_tokens") ?? 0
    let fiveMinute: UInt64
    let oneHour: UInt64
    if var split = try usage.object("cache_creation") {
      fiveMinute = try split.unsigned("ephemeral_5m_input_tokens") ?? 0
      oneHour = try split.unsigned("ephemeral_1h_input_tokens") ?? 0
    } else {
      fiveMinute = written
      oneHour = 0
    }
    guard fiveMinute.checkedAdding(oneHour) == written else {
      throw MalformedUsageRecord()
    }
    tokens = ClaudeTokenUsage(
      input: input,
      cacheRead: try usage.unsigned("cache_read_input_tokens") ?? 0,
      cacheWriteFiveMinute: fiveMinute,
      cacheWriteOneHour: oneHour,
      output: output,
    )
    let region: Options = try usage.string("inference_geo") == "us" ? .usInference : []
    options =
      switch try usage.string("speed") {
      case nil,
           "standard":
        region
      case "fast":
        region.union(.fastMode)
      default:
        nil
      }
    var tools = try usage.object("server_tool_use")
    webSearchRequests = try tools?.unsigned("web_search_requests") ?? 0
  }
}
