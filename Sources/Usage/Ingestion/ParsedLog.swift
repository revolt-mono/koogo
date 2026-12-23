import KoogoCore

struct ParsedLog: Sendable {
  let provider: Provider
  let metadata: UsageFileMetadata
  let events: [UsageEvent]
  let malformedLines: Int

  static func read(_ file: DiscoveredLog) throws -> ParsedLog {
    var parser = file.provider.logParser.init()
    var events = [UsageEvent]()
    var malformedLines = 0
    do {
      try LogFile.forEachLine(at: file.path) { line in
        do {
          if let event = try parser.parse(line) {
            events.append(event)
          }
        } catch {
          malformedLines += 1
        }
      }
    } catch is LogFile.DamagedArchive {
      malformedLines += 1
    }
    events.keepFinishedCopies()
    // copying a swift array shares the original buffer and its unused capacity.
    var retained = [UsageEvent]()
    retained.reserveCapacity(events.count)
    retained += events
    return ParsedLog(provider: file.provider, metadata: file.metadata, events: retained, malformedLines: malformedLines)
  }
}
