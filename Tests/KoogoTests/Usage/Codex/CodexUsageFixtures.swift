import Foundation

enum CodexLog {
  /// `zstd -3` of `session(input: 100, output: 20)`.
  static let compressedSession = Data(
    base64Encoded: """
      KLUv/WQQAgUIAJIOKx9gZ9sGA5pfNpPQU22z2N8nhEHwCBb2NNEQjSLIMYABg6Zp8iiqt4+ZkMbastJ3zNPMHjMtTQ51HDMNdE7NuHa8clvH+lLvPlxvD31J\
      EcVMajqwfUgQlhy93yIQeryyXBgIhaIdcnRF1y7Ht8c0gXbbI7XHNMCgab6UvqSPvtgL0JdaJaHc8ap1SW0Zs/LR1SX6eIHMJGSiTGQYAYVTHLIwnDxHd4tq\
      1oX1CwIeAPlgCbZWAFiwBAobAdTc6ALMAdWpmlzRI2vn5an2LMK0ifkAVBh/alalMkD2BY75O9uIhGXY2gCATYbWonkNYymY0DDg9mwtkBOSyzgmnAF9RZJi
      """
  )!

  static let followUpLine = tokenUsageRecord(usage(input: 50, output: 10), response: "second") + "\n"

  static func session(
    input: Int,
    output: Int,
    response: String = "response",
    model: String = "gpt-5.6-sol",
    usageTimestamp: String = UsageFixture.timestampText,
  ) -> String {
    [
      meta(),
      turn(model: model),
      tokenUsageRecord(usage(input: input, output: output), response: response, at: usageTimestamp),
      "",
    ].joined(separator: "\n")
  }

  static func meta() -> String {
    """
    {"timestamp":"2026-08-25T11:00:00.000Z","type":"session_meta","payload":{"id":"thread"}}
    """
  }

  static func turn(model: String = "gpt-5.6-sol") -> String {
    """
    {"timestamp":"2026-08-25T11:30:00.000Z","type":"turn_context","payload":{"turn_id":"turn","model":"\(model)","effort":"high"}}
    """
  }

  static func turnStarted() -> String {
    """
    {"timestamp":"2026-08-25T11:30:00.000Z","type":"event_msg","payload":{"type":"task_started","turn_id":"turn"}}
    """
  }

  static func threadSettings(serviceTier: String?) -> String {
    let serviceTierField = serviceTier.map { ",\"service_tier\":\"\($0)\"" } ?? ""
    return """
      {"timestamp":"2026-08-25T11:30:00.000Z","type":"event_msg","payload":{"type":"thread_settings_applied","thread_settings":{"model":"gpt-5.6-luna","reasoning_effort":"low"\(serviceTierField)}}}
      """
  }

  static func usage(input: Int, output: Int, cached: Int = 0, cacheWrite: Int? = nil) -> String {
    let cacheWriteField = cacheWrite.map { "\"cache_write_input_tokens\":\($0)," } ?? ""
    return """
      {"input_tokens":\(input),"cached_input_tokens":\(cached),\(cacheWriteField)"output_tokens":\(output),"reasoning_output_tokens":0,"total_tokens":\(input + output)}
      """
  }

  static func tokenUsageRecord(
    _ usage: String,
    response: String = "response",
    model: String? = nil,
    at timestamp: String = UsageFixture.timestampText,
  ) -> String {
    let modelField = model.map { "\"model\":\"\($0)\"," } ?? ""
    return """
      {"timestamp":"\(timestamp)","type":"token_usage_record","payload":{"thread_id":"thread","turn_id":"turn","session_id":"thread","root_turn_id":"turn","response_id":"\(response)",\(modelField)"usage":\(usage),"turn_token_usage":\(usage),"thread_token_usage":\(usage)}}
      """
  }
}
