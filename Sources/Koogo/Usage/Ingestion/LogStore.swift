import Foundation
import Synchronization

struct LogStore: ~Copyable {
  /// visits each event since `windowStart` once, from the logs written since then under `roots`.
  mutating func refresh(
    roots: [UsageLogRoot],
    since windowStart: Date,
    _ visit: (UsageEvent) -> Void,
  ) -> UsageIngestionStats {
    let logRoots = roots.map {
      UsageIngestionStats.LogRoot(
        provider: $0.provider,
        path: $0.path,
        exists: FileManager.default.fileExists(atPath: $0.path),
      )
    }

    var known = entries
    entries = Dictionary(minimumCapacity: known.count)
    var unopened = [(path: String, metadata: UsageFileMetadata, root: UsageLogRoot)]()
    for root in roots {
      root.forEachLog { path, metadata in
        guard metadata.modificationTime >= windowStart else {
          return
        }
        // removing the entry moves its log out, so the sync appends in place instead of copying its events.
        if var entry = known.removeValue(forKey: path) {
          entry.log.sync(observed: metadata)
          entries[path] = entry
        } else {
          unopened.append((path, metadata, root))
        }
      }
    }
    for (path, entry) in Self.open(unopened) {
      entries[path] = entry
    }

    var trackedFiles = EnumMap<Provider, Int> { _ in 0 }
    var malformedLines = EnumMap<Provider, Int> { _ in 0 }
    var unpricedModels = Set<ModelID>()
    var events = [UsageEvent]()
    // path order makes an exact tie between logs keep the first path's copy.
    for (_, entry) in entries.sorted(by: { $0.key < $1.key }) {
      trackedFiles[entry.provider] += 1
      malformedLines[entry.provider] += entry.log.droppedInput.malformedLines
      unpricedModels.formUnion(entry.log.droppedInput.unpricedModels(since: windowStart))
      events += entry.log.events
    }

    events.keepLatestRevisions()
    var eventCounts = EnumMap<Provider, Int> { _ in 0 }
    for event in events where event.record.timestamp >= windowStart {
      eventCounts[event.provider] += 1
      visit(event)
    }
    return UsageIngestionStats(
      logRoots: logRoots,
      trackedFiles: trackedFiles,
      events: eventCounts,
      malformedLines: malformedLines,
      unpricedModels: unpricedModels.sorted(),
    )
  }

  private struct Entry: Sendable {
    let provider: Provider
    var log: TrackedLog
  }

  private var entries = [String: Entry]()

  private static func open(
    _ files: [(path: String, metadata: UsageFileMetadata, root: UsageLogRoot)]
  ) -> [(path: String, entry: Entry)] {
    let opened = Mutex([(path: String, entry: Entry)]())
    let nextFile = Atomic(0)
    DispatchQueue.concurrentPerform(iterations: min(files.count, 4)) { _ in
      while case let index = nextFile.wrappingAdd(1, ordering: .relaxed).oldValue, index < files.count {
        let (path, metadata, root) = files[index]
        let file: any LogFile =
          if path.hasSuffix(".zst") {
            CompressedFile(path, observed: metadata)
          } else {
            AppendOnlyFile(path, observed: metadata)
          }
        if let log = TrackedLog(file, parser: root.parser) {
          opened.withLock { $0.append((path, Entry(provider: root.provider, log: log))) }
        }
      }
    }
    return opened.withLock { $0 }
  }
}
