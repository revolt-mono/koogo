import Darwin
import Foundation

/// differs whenever a regular file is replaced, appended, or rewritten.
struct UsageFileMetadata: Equatable, Sendable {
  init?(_ status: Darwin.stat) {
    guard status.st_mode & S_IFMT == S_IFREG else {
      return nil
    }
    device = status.st_dev
    inode = status.st_ino
    size = status.st_size
    modificationTime = Date(
      timeIntervalSince1970: TimeInterval(status.st_mtimespec.tv_sec)
        + TimeInterval(status.st_mtimespec.tv_nsec) / 1_000_000_000
    )
  }

  let device: dev_t
  let inode: ino_t
  let size: off_t
  let modificationTime: Date
}
