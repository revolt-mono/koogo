import Foundation
import Testing

@testable import Koogo

@MainActor
struct QuickActionModelTests {
  @Test
  func `scan failure carries the message and activating rescans`() async throws {
    let scans = Counter()
    let model = QuickActionModel<Int>(
      scan: {
        if scans.increment() == 1 {
          throw TestFailure()
        } else {
          3
        }
      },
      perform: { _ in },
    )

    model.refresh()
    try await Poll.until { model.phase == .scanFailed("test failure") }
    model.activate?()
    try await Poll.until { model.phase == .ready(3) }
  }

  @Test
  func `perform runs the action then rescans to nothing left`() async throws {
    let scans = Counter()
    let performed = Counter()
    let model = QuickActionModel(
      scan: { scans.increment() == 1 ? 7 : nil },
      perform: { targets in
        #expect(targets == 7)
        performed.increment()
      },
    )
    #expect(model.phase == .unscanned)
    model.refresh()
    try await Poll.until { model.phase == .ready(7) }

    model.activate?()

    try await Poll.until { model.phase == .empty }
    #expect(performed.value == 1)
    #expect(model.activate == nil)
  }

  @Test
  func `perform failure carries the message past refresh until activated`() async throws {
    let model = QuickActionModel(scan: { 1 }, perform: { _ in throw TestFailure() })
    model.refresh()
    try await Poll.until { model.phase == .ready(1) }

    model.activate?()
    try await Poll.until { model.phase == .performFailed("test failure") }

    model.refresh()
    #expect(model.phase == .performFailed("test failure"))
    model.activate?()
    try await Poll.until { model.phase == .ready(1) }
  }

  @Test
  func `refresh is ignored while the action runs`() async throws {
    let gate = Gate()
    let model = QuickActionModel(scan: { 1 }, perform: { _ in await gate.wait() })
    model.refresh()
    try await Poll.until { model.phase == .ready(1) }

    model.activate?()
    #expect(model.phase == .performing(1))
    model.refresh()
    #expect(model.phase == .performing(1))

    gate.open()
    try await Poll.until { model.phase == .ready(1) }
  }

  @Test
  func `refresh replaces the scan in flight`() async throws {
    let gate = Gate()
    let scans = Counter()
    let model = QuickActionModel(
      scan: {
        if scans.increment() == 1 {
          await gate.wait()
          return 1
        }
        return 2
      },
      perform: { _ in },
    )

    model.refresh()
    try await Poll.until { scans.value == 1 }
    guard case .scanning(let replaced) = model.phase else {
      Issue.record("the first scan is in flight")
      return
    }
    model.refresh()
    try await Poll.until { model.phase == .ready(2) }

    gate.open()
    await replaced.value

    #expect(model.phase == .ready(2))
  }

  @Test
  func `cancel drops the scan but not the action`() async throws {
    let gate = Gate()
    let scans = Counter()
    let scanning = QuickActionModel(
      scan: {
        scans.increment()
        await gate.wait()
        return 1
      },
      perform: { _ in },
    )
    let performing = QuickActionModel(scan: { 1 }, perform: { _ in await gate.wait() })
    performing.refresh()
    try await Poll.until { performing.phase == .ready(1) }
    performing.activate?()

    scanning.refresh()
    try await Poll.until { scans.value == 1 }
    scanning.cancel()
    performing.cancel()
    gate.open()

    try await Poll.until { performing.phase == .ready(1) }
    #expect(scanning.phase == .unscanned)
  }

  @Test
  func `scanless action is ready before and after performing`() async throws {
    let performed = Counter()
    let model = QuickActionModel(perform: { performed.increment() })

    #expect(model.activate != nil)
    model.activate?()
    #expect(model.activate == nil)

    try await Poll.until { model.activate != nil }
    #expect(performed.value == 1)
  }
}

private struct TestFailure: LocalizedError {
  var errorDescription: String? {
    "test failure"
  }
}

/// waiters resume once opened.
private struct Gate: Sendable {
  init() {
    let (stream, continuation) = AsyncStream<Never>.makeStream()
    opened = Task { for await _ in stream { } }
    self.continuation = continuation
  }

  func wait() async {
    await opened.value
  }

  func open() {
    continuation.finish()
  }

  private let opened: Task<Void, Never>
  private let continuation: AsyncStream<Never>.Continuation
}
