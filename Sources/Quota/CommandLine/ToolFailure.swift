enum ToolFailure: Error, Equatable {
  case notFound
  case upstreamDenied(ProviderUpstreamAccess.Denial)
  case timedOut
  case closed
  case invalidMessage
  case rpc(code: Int)

  static let invalidRequest = Self.rpc(code: -32600)
}
