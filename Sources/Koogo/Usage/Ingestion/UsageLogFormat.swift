import Foundation

struct UsageLogFormat: Sendable {
  init<Parser: UsageLogParser>(_: Parser.Type) {
    open = { path, metadata, windowStart in
      let file: any LogFile =
        if path.hasSuffix(".zst") {
          CompressedFile(path, observed: metadata)
        } else {
          AppendOnlyFile(path, observed: metadata)
        }
      return ParsedLog<Parser>(file, since: windowStart)
    }
  }

  let open: @Sendable (_ path: String, _ observed: UsageFileMetadata, _ windowStart: Date) -> (any TrackedLog)?
}
