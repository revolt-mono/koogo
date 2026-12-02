import Foundation

struct TrackedLog: Sendable {
  init?(_ file: any LogFile, parser: any UsageLogParser.Type) {
    self.file = file
    self.parser = parser.init()
    guard read() else {
      return nil
    }
  }

  private(set) var events = [UsageEvent]()
  private(set) var droppedInput = DroppedInput()

  mutating func sync(observed metadata: UsageFileMetadata) {
    if file.observe(metadata) {
      read()
    }
  }

  private var file: any LogFile
  private var parser: any UsageLogParser

  @discardableResult
  private mutating func read() -> Bool {
    let didRead = file.read(
      restart: {
        parser = type(of: parser).init()
        events = []
        droppedInput = DroppedInput()
      },
      consume: { line in
        do {
          switch try parser.parse(line) {
          case .event(let event): events.append(event)
          case .unpricedModel(let model, let timestamp): droppedInput.noteUnpricedModel(model, at: timestamp)
          case nil: break
          }
        } catch {
          droppedInput.noteMalformedLine()
        }
      },
    )
    events.keepLatestRevisions()
    return didRead
  }
}
