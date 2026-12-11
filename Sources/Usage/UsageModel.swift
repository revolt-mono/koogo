import Foundation
import KoogoCore
import Observation

@MainActor
@Observable
package final class UsageModel {
  package init(pipeline: UsagePipeline = UsagePipeline(), now: @escaping @MainActor () -> Date = { .now }) {
    self.pipeline = pipeline
    self.now = now
  }

  package private(set) var snapshot: UsageSnapshot?

  package func refresh(_ providers: [Provider]) {
    guard case .idle = state else {
      state = .queued(providers)
      return
    }
    let date = now()
    state = .running
    Task(priority: .utility) {
      snapshot = await pipeline.run(at: date, providers: providers).snapshot
      while case .queued(let next) = state {
        state = .running
        snapshot = await pipeline.run(at: now(), providers: next).snapshot
      }
      state = .idle
    }
  }

  private enum RefreshState {
    case idle
    case running
    case queued([Provider])
  }

  private let pipeline: UsagePipeline
  private let now: @MainActor () -> Date
  @ObservationIgnored private var state = RefreshState.idle
}
