struct Gate: Sendable {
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
