enum DailyUsageHover: Equatable {
  case outside
  case dwelling(on: Dot)
  case presenting(day: Int)

  struct Dot: Equatable {
    let day: Int
    let row: Int
  }

  var day: Int? {
    switch self {
    case .outside:
      nil
    case .dwelling(let dot):
      dot.day
    case .presenting(let day):
      day
    }
  }

  var presentedDay: Int? {
    if case .presenting(let day) = self {
      day
    } else {
      nil
    }
  }

  mutating func move(to dot: Dot) {
    self = presentedDay == nil ? .dwelling(on: dot) : .presenting(day: dot.day)
  }
}
