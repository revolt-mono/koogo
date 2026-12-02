import Foundation
import Synchronization

struct LogStore: ~Copyable {
  mutating func sync(roots: [UsageLogRoot], since windowStart: Date) {
    moveWindow(to: windowStart)
    logRoots = roots.map {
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
          entry.log.sync(observed: metadata, since: windowStart)
          entries[path] = entry
        } else {
          unopened.append((path, metadata, root))
        }
      }
    }
    for (path, entry) in Self.open(unopened, since: windowStart) {
      entries[path] = entry
    }
  }

  func collect(_ visit: (UsageEvent) -> Void) -> UsageIngestionStats {
    var trackedFiles = EnumMap<Provider, Int> { _ in 0 }
    var malformedLines = EnumMap<Provider, Int> { _ in 0 }
    var unpricedModels = Set<ModelID>()
    var events = [UsageEvent]()
    // path order makes an exact tie between logs keep the first path's copy.
    for (_, entry) in entries.sorted(by: { $0.key < $1.key }) {
      trackedFiles[entry.provider] += 1
      malformedLines[entry.provider] += entry.log.droppedInput.malformedLines
      unpricedModels.formUnion(entry.log.droppedInput.unpricedModels)
      events += entry.log.events
    }

    events.keepLatestRevisions()
    var eventCounts = EnumMap<Provider, Int> { _ in 0 }
    for event in events {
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
  private var logRoots = [UsageIngestionStats.LogRoot]()
  private var windowStart = Date.distantPast

  private static func open(
    _ files: [(path: String, metadata: UsageFileMetadata, root: UsageLogRoot)],
    since windowStart: Date,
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
        if let log = TrackedLog(file, parser: root.parser, since: windowStart) {
          opened.withLock { $0.append((path, Entry(provider: root.provider, log: log))) }
        }
      }
    }
    return opened.withLock { $0 }
  }

  private mutating func moveWindow(to windowStart: Date) {
    if windowStart < self.windowStart {
      entries.removeAll(keepingCapacity: true)
    } else if windowStart > self.windowStart {
      var index = entries.startIndex
      while index != entries.endIndex {
        entries.values[index].log.discard(before: windowStart)
        entries.formIndex(after: &index)
      }
    }
    self.windowStart = windowStart
  }
}
