import Testing

enum Poll {
  static func until(
    isolation _: isolated (any Actor)? = #isolation,
    timeout: Duration = .seconds(5),
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: () async throws -> Bool,
  ) async throws {
    let deadline = ContinuousClock.now + timeout
    var met = try await condition()
    while !met, ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(10))
      met = try await condition()
    }
    try #require(met, "condition not met within timeout", sourceLocation: sourceLocation)
  }
}
