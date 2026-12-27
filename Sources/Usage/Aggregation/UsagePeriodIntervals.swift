import Foundation

enum UsagePeriod: String, CaseIterable, Sendable, Encodable, CodingKeyRepresentable {
  case today
  case last7Days
  case last30Days

  var title: String {
    switch self {
    case .today:
      "Today"
    case .last7Days:
      "7 days"
    case .last30Days:
      "30 days"
    }
  }

  var dayCount: Int {
    switch self {
    case .today:
      1
    case .last7Days:
      7
    case .last30Days:
      30
    }
  }
}

struct UsagePeriodIntervals: Sendable {
  init(containing date: Date, calendar: Calendar) {
    guard let todayInterval = calendar.dateInterval(of: .day, for: date) else {
      preconditionFailure("calendar must provide day intervals")
    }
    last30DayStarts = Array(
      sequence(first: todayInterval.start) { calendar.startOfDay(for: $0.addingTimeInterval(-1)) }
        .prefix(UsagePeriod.last30Days.dayCount)
    )
    end = todayInterval.end
  }

  let last30DayStarts: [Date]

  var windowStart: Date {
    last30DayStarts[last30DayStarts.count - 1]
  }

  func last30DayIndex(containing timestamp: Date) -> Int? {
    timestamp < end ? last30DayStarts.firstIndex { $0 <= timestamp } : nil
  }

  private let end: Date
}
