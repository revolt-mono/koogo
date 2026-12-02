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

    let known = logs
    logs = Dictionary(minimumCapacity: known.count)
    var changed = [(path: String, metadata: UsageFileMetadata, root: UsageLogRoot)]()
    for root in roots {
      root.forEachLog { path, metadata in
        guard metadata.modificationTime >= windowStart else {
          return
        }
        if let log = known[path], log.metadata == metadata {
          logs[path] = log
        } else {
          changed.append((path, metadata, root))
        }
      }
    }
    let read = Mutex([(path: String, log: Log)]())
    DispatchQueue.concurrentPerform(iterations: changed.count) { [changed] index in
      let (path, metadata, root) = changed[index]
      if let log = Log(path: path, metadata: metadata, root: root) {
        read.withLock { $0.append((path, log)) }
      }
    }
    for (path, log) in read.withLock({ $0 }) {
      logs[path] = log
    }

    var trackedFiles = EnumMap<Provider, Int> { _ in 0 }
    var malformedLines = EnumMap<Provider, Int> { _ in 0 }
    var unpricedModels = Set<ModelID>()
    var events = [UsageEvent]()
    // path order makes an exact tie between logs keep the first path's copy.
    for (_, log) in logs.sorted(by: { $0.key < $1.key }) {
      trackedFiles[log.provider] += 1
      malformedLines[log.provider] += log.droppedInput.malformedLines
      unpricedModels.formUnion(log.droppedInput.unpricedModels(since: windowStart))
      events += log.events.filter { $0.record.timestamp >= windowStart }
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

  private struct Log: Sendable {
    /// nil when the file could not be read to its end, which leaves it untracked for the next refresh to retry.
    init?(path: String, metadata: UsageFileMetadata, root: UsageLogRoot) {
      var parser = root.parser.init()
      var events = [UsageEvent]()
      var droppedInput = DroppedInput()
      let wasRead = LogFile.forEachLine(at: path) { line in
        do {
          switch try parser.parse(line) {
          case .event(let event): events.append(event)
          case .unpricedModel(let model, let timestamp): droppedInput.noteUnpricedModel(model, at: timestamp)
          case nil: break
          }
        } catch {
          droppedInput.noteMalformedLine()
        }
      }
      guard wasRead else {
        return nil
      }
      events.keepLatestRevisions()
      provider = root.provider
      self.metadata = metadata
      self.events = events
      self.droppedInput = droppedInput
    }

    let provider: Provider
    let metadata: UsageFileMetadata
    let events: [UsageEvent]
    let droppedInput: DroppedInput
  }

  private var logs = [String: Log]()
}
