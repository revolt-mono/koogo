import Foundation

extension Locale {
  package static let display = Locale(identifier: "en_US@hours=h23")
}

extension FormatStyle where Self == Date.FormatStyle {
  package static var displayDay: Self {
    Date.FormatStyle(locale: .display).month(.abbreviated).day()
  }

  package static var displayMoment: Self {
    Date.FormatStyle(date: .complete, time: .shortened, locale: .display)
  }
}

extension FormatStyle where Self == Duration.UnitsFormatStyle {
  package static func displayUnits(allowed: Set<Duration.UnitsFormatStyle.Unit>) -> Self {
    Duration.UnitsFormatStyle(
      allowedUnits: allowed,
      width: .narrow,
      maximumUnitCount: 2,
      fractionalPart: .hide(rounded: .towardZero),
    )
    .locale(.display)
  }
}
