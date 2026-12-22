import Foundation
import KoogoCore
import Synchronization
import System

struct LogStore {
  private(set) var logs = [String: ParsedLog]()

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
    var unreadable = EnumMap<Provider, Int> { _ in 0 }
    for root in roots {
      root.forEachLog { result in
        switch result {
        case .success(let file):
          guard file.metadata.modificationTime >= windowStart else { return }
          if let cached = logs[file.path], cached.metadata == file.metadata {
            tracked[file.path] = cached
          } else {
            changed.append(file)
          }

        case .failure(.noSuchFileOrDirectory):
          break

        case .failure:
          unreadable[root.provider] += 1
        }
      }
    }
    let progress = Mutex((logs: consume tracked, unreadable: unreadable))
    DispatchQueue.concurrentPerform(iterations: changed.count) { [changed] index in
      let file = changed[index]
      do {
        let log = try ParsedLog.read(file)
        progress.withLock { $0.logs[file.path] = log }
      } catch Errno.noSuchFileOrDirectory {
        // codex can archive or compress a log between the walk and the read.
      } catch {
        progress.withLock { $0.unreadable[file.root.provider] += 1 }
      }
    }
    (logs, unreadable) = progress.withLock { $0 }
    return UsageIngestion(roots: locations, logs: logs, unreadable: unreadable, since: windowStart)
  }
}
