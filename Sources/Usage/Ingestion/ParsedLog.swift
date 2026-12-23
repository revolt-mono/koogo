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
      // rereading an unchanged archive cannot recover more, so the decoded lines stay tracked.
      malformedLines += 1
    }
    events.keepFinishedCopies()
    // appending leaves up to twice the room the events need, and a copy of the whole array shares that buffer.
    var retained = [UsageEvent]()
    retained.reserveCapacity(events.count)
    retained += events
    return ParsedLog(provider: file.provider, metadata: file.metadata, events: retained, malformedLines: malformedLines)
  }
}
