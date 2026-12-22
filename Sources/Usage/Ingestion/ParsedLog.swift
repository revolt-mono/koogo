import KoogoCore

struct ParsedLog: Sendable {
  let provider: Provider
  let metadata: UsageFileMetadata
  let events: [UsageEvent]
  let droppedInput: DroppedInput

  static func read(_ file: DiscoveredLog) throws -> ParsedLog {
    var parser = file.root.parser.init()
    var events = [UsageEvent]()
    var droppedInput = DroppedInput()
    do {
      try LogFile.forEachLine(at: file.path) { line in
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
    } catch is LogFile.DamagedArchive {
      // rereading an unchanged archive cannot recover more, so the decoded lines stay tracked.
      droppedInput.noteMalformedLine()
    }
    events.keepLatestRevisions()
    // appending leaves up to twice the room the events need, and a copy of the whole array shares that buffer.
    var retained = [UsageEvent]()
    retained.reserveCapacity(events.count)
    retained += events
    return ParsedLog(provider: file.root.provider, metadata: file.metadata, events: retained, droppedInput: droppedInput)
  }
}
