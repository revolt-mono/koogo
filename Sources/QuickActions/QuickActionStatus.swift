enum QuickActionStatus {
  case idle(String, count: Int? = nil, help: String? = nil)
  case busy(String)
  case failed(String, help: String)

  var detail: String {
    switch self {
    case .idle(let detail, _, _),
         .busy(let detail),
         .failed(let detail, _):
      detail
    }
  }

  var help: String {
    switch self {
    case .idle(_, _, let help?),
         .failed(_, let help):
      help
    case .idle(_, _, nil),
         .busy:
      detail
    }
  }

  var isFailure: Bool {
    if case .failed = self {
      true
    } else {
      false
    }
  }
}
