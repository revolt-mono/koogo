import KoogoCore
import os

struct UsageIngestionStats: Sendable, Encodable {
  struct LogRoot: Equatable, Sendable, Encodable {
    let provider: Provider
    let path: String
    let exists: Bool
  }

  let logRoots: [LogRoot]
  let trackedFiles: EnumMap<Provider, Int>
  let events: EnumMap<Provider, Int>
  let unreadablePaths: EnumMap<Provider, Int>
  let malformedLines: EnumMap<Provider, Int>
  let unpricedModels: [ModelID]

  func log(duration: Duration) {
    let files = trackedFiles.values.reduce(0, +)
    let eventCount = events.values.reduce(0, +)
    Logger.usage.info(
      """
      refresh files=\(files, privacy: .public) events=\(eventCount, privacy: .public) \
      duration=\(duration, privacy: .public)
      """
    )
    for (kind, counts) in [("unreadable paths", unreadablePaths), ("malformed lines", malformedLines)] {
      let dropped = counts.entries.filter { $0.value > 0 }.map { "\($0.key.rawValue)=\($0.value)" }
      if !dropped.isEmpty {
        Logger.usage.warning("dropped \(kind, privacy: .public): \(dropped.joined(separator: ","), privacy: .public)")
      }
    }
    if !unpricedModels.isEmpty {
      let models = unpricedModels.map(\.description).joined(separator: ",")
      Logger.usage.warning("dropped events without a price: \(models, privacy: .public)")
    }
  }
}
