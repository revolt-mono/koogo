import Foundation
import KoogoCore

struct UsageIngestion {
  init(
    roots: [UsageIngestionStats.LogRoot],
    logs: [String: ParsedLog],
    unreadable: EnumMap<Provider, Int>,
    since windowStart: Date,
  ) {
    // path order makes an exact tie between logs keep the first path's copy.
    let ordered = logs.sorted { $0.key < $1.key }.lazy.map(\.value)
    let grouped = Dictionary(grouping: ordered, by: \.provider)
    var records = [Provider: [UsageRecord]]()
    var unpricedModels = Set<ModelID>()
    for provider in Set(roots.map(\.provider)) {
      let files = grouped[provider] ?? []
      var batch = [UsageEvent]()
      batch.reserveCapacity(files.reduce(0) { $0 + $1.events.count })
      for file in files {
        unpricedModels.formUnion(file.droppedInput.unpricedModels(since: windowStart))
        for event in file.events where event.record.timestamp >= windowStart {
          batch.append(event)
        }
      }
      batch.keepLatestRevisions()
      records[provider] = batch.map(\.record)
    }
    self.records = records
    stats = UsageIngestionStats(
      logRoots: roots,
      trackedFiles: EnumMap { grouped[$0]?.count ?? 0 },
      events: EnumMap { records[$0]?.count ?? 0 },
      unreadablePaths: unreadable,
      malformedLines: EnumMap { provider in
        grouped[provider, default: []].reduce(0) { $0 + $1.droppedInput.malformedLines }
      },
      unpricedModels: unpricedModels.sorted(),
    )
  }

  let records: [Provider: [UsageRecord]]
  let stats: UsageIngestionStats
}
