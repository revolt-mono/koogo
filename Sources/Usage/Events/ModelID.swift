enum ModelID: Hashable, Comparable, Sendable {
  case named(String)
  /// pi bills one model through several providers, and either name can contain a slash.
  indirect case routed(provider: String, model: String)

  var name: String {
    switch self {
    case .named(let name),
         .routed(_, let name): name
    }
  }
}

extension ModelID: ExpressibleByStringLiteral {
  init(stringLiteral value: String) {
    self = .named(value)
  }
}

extension ModelID: CustomStringConvertible {
  var description: String {
    switch self {
    case .named(let name): name
    case .routed(let provider, let model): "\(provider)/\(model)"
    }
  }
}

extension ModelID: Encodable {
  func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(description)
  }
}
