import Foundation

enum PiLog {
  static func assistant(
    id: String,
    model: String,
    usage: String,
    requestedAt date: Date = UsageFixture.timestamp,
  ) -> String {
    """
    {"type":"message","id":"\(id)","parentId":null,"timestamp":"\(UsageFixture.timestampText)","message":{"role":"assistant","provider":"provider","model":"\(model)","timestamp":\(UInt64(date.timeIntervalSince1970 * 1_000)),"usage":\(usage)}}
    """
  }

  static func usage(tokens: Int, cost: String) -> String {
    """
    {"totalTokens":\(tokens),"cost":{"total":\(cost)}}
    """
  }
}
