import Foundation
import PanelUI

struct Measure {
  let value: String
  let unit: String

  var text: String {
    value + (unit == "%" ? "" : " ") + unit
  }
}

extension Measure {
  init(bytes: UInt64) {
    let gigabyte = Double(1 << 30)
    let megabyte = Double(1 << 20)
    let (value, unit) =
      if Double(bytes) >= gigabyte {
        ((Double(bytes) / gigabyte).formatted(.activityNumber(decimals: 2)), "GB")
      } else {
        ((Double(bytes) / megabyte).formatted(.activityNumber(decimals: 0)), "MB")
      }
    self.init(value: value, unit: unit)
  }

  init(fraction: Double) {
    let value = (fraction * 100).formatted(.activityNumber(decimals: 0))
    self.init(value: value, unit: "%")
  }

  init(watts: Double) {
    let value = watts.formatted(.activityNumber(decimals: 1))
    self.init(value: value, unit: "W")
  }
}

extension CPUCores {
  var summary: String {
    switch self {
    case .uniform(let count): "\(count) cores"
    case .hybrid(let performance, let efficiency): "\(performance)P · \(efficiency)E"
    }
  }
}

extension BatteryState.Supply {
  var label: String {
    switch self {
    case .charging(_?): "To full"
    case .discharging(_?): "Time left"
    case .charging(nil),
         .external,
         .discharging(nil): "Power"
    }
  }

  var value: String {
    switch self {
    case .charging(let estimate?),
         .discharging(let estimate?): estimate.formatted(.batteryEstimate)
    case .charging(nil): "Charging"
    case .external: "Adapter"
    case .discharging(nil): "Battery"
    }
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Double> {
  fileprivate static func activityNumber(decimals: Int) -> Self {
    .number
      .locale(.display)
      .precision(.fractionLength(decimals))
      .rounded(rule: .toNearestOrAwayFromZero)
  }
}

extension FormatStyle where Self == Duration.UnitsFormatStyle {
  fileprivate static var batteryEstimate: Self {
    .displayUnits(allowed: [.hours, .minutes])
  }
}
