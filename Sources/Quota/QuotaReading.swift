import KoogoCore
import os

package enum QuotaUnavailability: String, Encodable, Sendable {
  case binaryNotFound
  case timedOut
  case sessionFailed
  case invalidMessage
  case emptyLimits
  /// the tool determined locally that plan limits do not apply, such as for an api key.
  case noPlan
}

package enum QuotaReading: Equatable, Sendable {
  case available(QuotaSnapshot)
  case unavailable(QuotaUnavailability)
  case paused(ProviderUpstreamAccess.Denial)

  init(_ snapshot: QuotaSnapshot?) {
    self = snapshot.map(Self.available) ?? .unavailable(.emptyLimits)
  }

  init(_ failure: ToolFailure) {
    self =
      switch failure {
      case .upstreamDenied(let reason): .paused(reason)
      case .notFound: .unavailable(.binaryNotFound)
      case .timedOut: .unavailable(.timedOut)
      case .closed,
           .rpc: .unavailable(.sessionFailed)
      case .invalidMessage: .unavailable(.invalidMessage)
      }
  }

  var denial: ProviderUpstreamAccess.Denial? {
    guard case .paused(let reason) = self else { return nil }
    return reason
  }

  var snapshot: QuotaSnapshot? {
    guard case .available(let snapshot) = self else { return nil }
    return snapshot
  }

  func log(for provider: QuotaProvider) {
    let outcome =
      switch self {
      case .available: "available"
      case .unavailable(let reason): "unavailable reason=\(reason.rawValue)"
      case .paused(let reason): "paused reason=\(reason.rawValue)"
      }
    Logger.quota.info("\(provider.rawValue, privacy: .public) fetch \(outcome, privacy: .public)")
  }
}

extension QuotaReading: Encodable {
  package func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .available(let snapshot):
      try container.encode("available", forKey: .state)
      try container.encode(snapshot, forKey: .snapshot)

    case .unavailable(let reason):
      try container.encode("unavailable", forKey: .state)
      try container.encode(reason, forKey: .reason)

    case .paused(let reason):
      try container.encode("paused", forKey: .state)
      try container.encode(reason, forKey: .reason)
    }
  }

  private enum CodingKeys: CodingKey {
    case state
    case reason
    case snapshot
  }
}
