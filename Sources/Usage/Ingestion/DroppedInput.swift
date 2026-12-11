import Foundation

struct DroppedInput: Sendable {
  private(set) var malformedLines = 0

  func unpricedModels(since windowStart: Date) -> some Collection<ModelID> {
    unpricedModelLastUse.filter { $0.value >= windowStart }.keys
  }

  mutating func noteMalformedLine() {
    malformedLines += 1
  }

  mutating func noteUnpricedModel(_ model: ModelID, at timestamp: Date) {
    unpricedModelLastUse[model] = max(unpricedModelLastUse[model] ?? timestamp, timestamp)
  }

  private var unpricedModelLastUse = [ModelID: Date]()
}
