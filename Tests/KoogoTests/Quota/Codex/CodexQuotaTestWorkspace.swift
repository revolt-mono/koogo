import Foundation

struct CodexQuotaTestWorkspace: ScriptedToolWorkspace {
  static let resetCredit = """
    {"id":"credit-a","resetType":"codexRateLimits","status":"available","grantedAt":1700000000,"expiresAt":4102444800,"title":"Usage reset","description":"Reset eligible usage limits"}
    """

  let root: URL

  static func rateLimitsResponse(
    windowMinutes: Int = 300,
    resetCount: Int? = nil,
    credits: String = "null",
  ) -> String {
    let resetCredits = resetCount.map { #"{"availableCount":\#($0),"credits":\#(credits)}"# } ?? "null"
    return """
      {"id":2,"result":{"rateLimits":{"limitId":"codex","planType":"prolite","primary":{"usedPercent":25,"windowDurationMins":\(windowMinutes),"resetsAt":1700000000},"secondary":null},"rateLimitResetCredits":\(resetCredits)}}
      """
  }

  func makeAppServer(
    quotaResponse: String = rateLimitsResponse(resetCount: 1, credits: "[\(resetCredit)]"),
    consumeResponse: String = "{\"id\":2,\"result\":{\"outcome\":\"reset\"}}",
    onStart: String = "",
    onConsume: String = "",
  ) throws -> URL {
    try TestExecutable.make(
      in: root,
      script: """
        \(prologue)
        \(onStart)
        while IFS= read -r request; do
          printf '%s\\n' "$request" >> '\(requestsFile.path)'
          case "$request" in
            *'"initialize"'*)
              printf '%s\\n' '{"id":1,"result":{}}' ;;
            *rateLimits*read*)
              printf '%s\\n' '{"method":"unrelated/notification","params":{}}'
              printf '%s\\n' '\(quotaResponse.replacing("\n", with: ""))' ;;
            *ResetCredit*consume*)
              \(onConsume)
              printf '%s\\n' '\(consumeResponse)' ;;
          esac
        done
        """,
    )
  }
}
