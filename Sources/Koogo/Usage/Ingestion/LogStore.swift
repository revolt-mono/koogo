import Foundation
import Synchronization

struct LogStore {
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

    var tracked = [String: Log](minimumCapacity: logs.count)
    var changed = [(path: String, metadata: UsageFileMetadata, root: UsageLogRoot)]()
    for root in roots {
      root.forEachLog { path, metadata in
        guard metadata.modificationTime >= windowStart else {
          return
        }
        if let log = logs[path], log.metadata == metadata {
          tracked[path] = log
        } else {
          changed.append((path, metadata, root))
        }
      }
    }
    let read = Mutex([(path: String, log: Log)]())
    DispatchQueue.concurrentPerform(iterations: changed.count) { [changed] index in
      let (path, metadata, root) = changed[index]
      if let log = try? Log(path: path, metadata: metadata, root: root) {
        read.withLock { $0.append((path, log)) }
      }
    }
    for (path, log) in read.withLock({ $0 }) {
      tracked[path] = log
    }
    logs = tracked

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
    init(path: String, metadata: UsageFileMetadata, root: UsageLogRoot) throws {
      var parser = root.parser.init()
      var events = [UsageEvent]()
      var droppedInput = DroppedInput()
      try LogFile.forEachLine(at: path) { line in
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
      events.keepLatestRevisions()
      // appending leaves up to twice the room the events need, and a copy of the whole array shares that buffer.
      var retained = [UsageEvent]()
      retained.reserveCapacity(events.count)
      retained += events
      provider = root.provider
      self.metadata = metadata
      self.events = retained
      self.droppedInput = droppedInput
    }

    let provider: Provider
    let metadata: UsageFileMetadata
    let events: [UsageEvent]
    let droppedInput: DroppedInput
  }

  private var logs = [String: Log]()
}
