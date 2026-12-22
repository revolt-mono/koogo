import AppKit
import SwiftUI
import Testing

@testable import Activity

struct ActivityPageTests {
  @Test @MainActor
  func `sampling runs while the page is shown and stops once it leaves`() async throws {
    let started = Counter()
    let cancelled = Counter()
    let model = ActivityModel(interval: .milliseconds(1)) {
      if started.increment() > 3 {
        do {
          try await Task.sleep(for: .seconds(60))
        } catch {
          cancelled.increment()
          throw error
        }
      }
      return ActivitySample.stub()
    }
    let host = NSHostingView(rootView: ActivityPage(isShown: true).environment(model))
    host.layoutSubtreeIfNeeded()
    try await Poll.until { started.value == 4 }
    #expect(model.cpuTrend.count == 3)

    host.rootView = ActivityPage(isShown: false).environment(model)
    host.layoutSubtreeIfNeeded()

    try await Poll.until { cancelled.value == 1 }
    // a wrongly restarted monitor samples within a few main actor turns.
    for _ in 0..<100 { await Task.yield() }
    #expect(started.value == 4)
  }
}
