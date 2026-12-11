import Foundation
import Synchronization

struct LogStore {
  mutating func refresh(roots: [UsageLogRoot], since windowStart: Date) -> UsageIngestion {
    let locations = roots.map {
      UsageIngestionStats.LogRoot(
        provider: $0.provider,
        path: $0.path,
        exists: FileManager.default.fileExists(atPath: $0.path),
      )
    }
    var tracked = [String: ParsedLog](minimumCapacity: logs.count)
    var changed = [DiscoveredLog]()
    for root in roots {
      root.forEachLog { file in
        guard file.metadata.modificationTime >= windowStart else { return }
        if let cached = logs[file.path], cached.metadata == file.metadata {
          tracked[file.path] = cached
        } else {
          changed.append(file)
        }
      }
    }
    let parsed = Mutex(consume tracked)
    DispatchQueue.concurrentPerform(iterations: changed.count) { [changed] index in
      let file = changed[index]
      if let log = try? ParsedLog.read(file) {
        parsed.withLock { $0[file.path] = log }
      }
    }
    logs = parsed.withLock { $0 }
    return UsageIngestion(roots: locations, logs: logs, since: windowStart)
  }

  private var logs = [String: ParsedLog]()
}
