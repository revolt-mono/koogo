import Darwin

struct UsageLogRoot: Sendable {
  let provider: Provider
  let path: String
  let parser: any UsageLogParser.Type

  /// follows a symlinked root, and skips symlinks and hidden entries below it.
  func forEachLog(_ body: (_ path: String, _ metadata: UsageFileMetadata) -> Void) {
    var paths: [UnsafeMutablePointer<CChar>?] = [strdup(path), nil]
    defer { free(paths[0]) }
    guard let stream = fts_open(&paths, FTS_PHYSICAL | FTS_NOCHDIR | FTS_COMFOLLOW, nil) else {
      return
    }
    defer { fts_close(stream) }
    while let entry = fts_read(stream) {
      let info = Int32(entry.pointee.fts_info)
      let status = entry.pointee.fts_statp.pointee
      let isHidden =
        UInt8(bitPattern: entry.pointee.fts_name) == UInt8(ascii: ".") || status.st_flags & UInt32(UF_HIDDEN) != 0
      if entry.pointee.fts_level > 0, isHidden {
        if info == FTS_D {
          fts_set(stream, entry, FTS_SKIP)
        }
        continue
      }
      guard info == FTS_F, let metadata = UsageFileMetadata(status: status) else {
        continue
      }
      let path = String(cString: entry.pointee.fts_path)
      // codex compresses rollouts a week after their last write.
      if path.hasSuffix(".jsonl") || path.hasSuffix(".jsonl.zst") {
        body(path, metadata)
      }
    }
  }
}
