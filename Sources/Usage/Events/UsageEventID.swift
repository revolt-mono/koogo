struct UsageEventID: Hashable, Sendable {
  init(fields: (inout Hasher) -> Void) {
    var hasher = Hasher()
    fields(&hasher)
    digest = hasher.finalize()
  }

  private let digest: Int
}
