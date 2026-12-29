import Foundation

struct PiUsageLogParser: UsageLogParser {
  static func entry(in line: inout JSONObject) throws(MalformedUsageRecord) -> UsageEvent? {
    guard let billed = try record(&line), billed.processedTokens > 0 || billed.cost > .zero else {
      return nil
    }
    guard let id = try line.string("id") else {
      throw MalformedUsageRecord()
    }
    return UsageEvent(
      id: UsageEventID {
        $0.combine(id)
        $0.combine(billed.timestamp)
      },
      timestamp: billed.timestamp,
      processedTokens: billed.processedTokens,
      charge: .priced(billed.cost, model: billed.model),
    )
  }

  private static func record(_ line: inout JSONObject) throws(MalformedUsageRecord) -> UsageRecord? {
    switch try line.string("type") {
    case "message":
      guard var message = try line.object("message") else {
        throw MalformedUsageRecord()
      }
      return try record(message: &message)

    case "usage":
      guard var usage = try line.object("usage") else {
        throw MalformedUsageRecord()
      }
      return try record(&usage, model: try route(&line), at: try line.date("timestamp"))

    case "compaction",
         "branch_summary":
      guard var usage = try line.object("usage") else {
        return nil
      }
      return try record(&usage, model: nil, at: try line.date("timestamp"))

    default:
      return nil
    }
  }

  private static func record(message: inout JSONObject) throws(MalformedUsageRecord) -> UsageRecord? {
    let role = try message.string("role")
    guard role == "assistant" || role == "toolResult", var usage = try message.object("usage") else {
      return nil
    }
    let model = role == "assistant" ? try route(&message) : nil
    let sentAt = try message.unsigned("timestamp").map { Date(timeIntervalSince1970: TimeInterval($0) / 1_000) }
    return try record(&usage, model: model, at: sentAt)
  }

  private static func record(
    _ usage: inout JSONObject,
    model: ModelID?,
    at timestamp: Date?,
  ) throws(MalformedUsageRecord) -> UsageRecord {
    var cost = try usage.object("cost")
    guard
      let timestamp,
      let tokens = try usage.unsigned("totalTokens"),
      let billed = try cost?.decimal("total").flatMap(Picodollars.init(usd:))
    else {
      throw MalformedUsageRecord()
    }
    return UsageRecord(timestamp: timestamp, processedTokens: tokens, cost: billed, model: model)
  }

  private static func route(_ entry: inout JSONObject) throws(MalformedUsageRecord) -> ModelID? {
    guard let provider = try entry.string("provider"), let model = try entry.string("model") else {
      throw MalformedUsageRecord()
    }
    return provider.isEmpty || model.isEmpty ? nil : .routed(provider: provider, model: model)
  }
}
