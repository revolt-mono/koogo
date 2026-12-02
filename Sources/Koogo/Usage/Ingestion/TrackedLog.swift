import Foundation

struct TrackedLog: Sendable {
  init?(_ file: any LogFile, parser: any UsageLogParser.Type, since windowStart: Date) {
    self.file = file
    self.parser = parser.init()
    guard read(since: windowStart) else {
      return nil
    }
  }

  private(set) var events = UsageEventIndex()
  private(set) var droppedInput = DroppedInput()

  mutating func sync(observed metadata: UsageFileMetadata, since windowStart: Date) {
    if file.observe(metadata) {
      read(since: windowStart)
    }
  }

  mutating func discard(before windowStart: Date) {
    events.discard(before: windowStart)
    droppedInput.discard(before: windowStart)
  }

  private var file: any LogFile
  private var parser: any UsageLogParser

  @discardableResult
  private mutating func read(since windowStart: Date) -> Bool {
    events.update { batch in
      file.read(
        restart: {
          parser = type(of: parser).init()
          batch.removeAll()
          droppedInput = DroppedInput()
        },
        consume: { line in
          do {
            switch try parser.parse(line) {
            case .event(let event) where event.record.timestamp >= windowStart:
              batch.insert(event)
            case .unpricedModel(let model, let timestamp) where timestamp >= windowStart:
              droppedInput.noteUnpricedModel(model, at: timestamp)
            case .event,
                 .unpricedModel,
                 nil:
              break
            }
          } catch {
            droppedInput.noteMalformedLine()
          }
        },
      )
    }
  }
}
