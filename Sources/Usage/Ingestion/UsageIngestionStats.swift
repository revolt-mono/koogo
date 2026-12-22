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
    let malformed = malformedLines.entries.filter { $0.value > 0 }
    if !malformed.isEmpty {
      let counts = malformed.map { "\($0.key.rawValue)=\($0.value)" }.sorted().joined(separator: ",")
      Logger.usage.warning("dropped malformed lines: \(counts, privacy: .public)")
    }
    if !unpricedModels.isEmpty {
      let models = unpricedModels.map(\.description).joined(separator: ",")
      Logger.usage.warning("dropped events without a price: \(models, privacy: .public)")
    }
  }
}
