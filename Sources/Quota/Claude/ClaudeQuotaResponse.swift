import Foundation
import KoogoCore

struct ClaudeQuotaResponse: Decodable {
  struct Window: Decodable {
    let displayName: String?
    /// null before the window starts.
    let utilization: Double?
    let resetsAt: Date?

    func quotaWindow(_ title: String) -> QuotaWindow? {
      utilization.map { QuotaWindow(title: title, usedPercent: $0, resetsAt: resetsAt) }
    }
  }

  struct RateLimits: Decodable {
    let fiveHour: Window?
    let sevenDay: Window?
    let modelScoped: [Window]?
  }

  /// claude determines plan eligibility locally, including offline.
  let rateLimitsAvailable: Bool
  /// null while the usage endpoint is unreachable.
  let rateLimits: RateLimits?
  let subscriptionType: String?

  var reading: QuotaReading {
    guard rateLimitsAvailable else { return .unavailable(.noPlan) }
    guard let rateLimits else { return .unavailable(.emptyLimits) }
    let account = [
      rateLimits.fiveHour?.quotaWindow("Session"),
      rateLimits.sevenDay?.quotaWindow("Weekly"),
    ].compactMap { $0 }
    let models = (rateLimits.modelScoped ?? []).compactMap { window in
      window.displayName?.trimmingCharacters(in: .whitespaces).nonEmpty.flatMap(window.quotaWindow)
    }
    return QuotaReading(
      QuotaSnapshot(
        plan: subscriptionType.map(\.capitalized),
        windows: account + models.sorted { $0.title < $1.title },
      )
    )
  }
}

struct ClaudeControlResponse: Decodable {
  struct Envelope: Decodable {
    let subtype: String
    let response: ClaudeQuotaResponse?
  }

  let type: String
  let response: Envelope?

  var reply: ClaudeQuotaResponse? {
    get throws {
      guard type == "control_response", let response else { return nil }
      guard response.subtype == "success", let reply = response.response else {
        throw ToolFailure.invalidMessage
      }
      return reply
    }
  }
}
