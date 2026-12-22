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
    let previous = state
    state = .queued(providers)
    guard case .idle = previous else { return }
    Task(priority: .utility) {
      while case .queued(let providers) = state {
        state = .running
        snapshot = await pipeline.run(at: now(), providers: providers).snapshot
      }
      state = .idle
    }
  }

  private enum RefreshState {
    case idle
    case queued([Provider])
    case running
  }

  private let pipeline: UsagePipeline
  private let now: @MainActor () -> Date
  @ObservationIgnored private var state = RefreshState.idle
}
