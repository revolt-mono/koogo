import Foundation
import PanelUI

enum Measure {
  static func bytes(_ count: UInt64) -> String {
    let megabytes = Double(count) / Double(1 << 20)
    return if megabytes.rounded() < 1_024 {
      "\(megabytes.formatted(.activityNumber(decimals: 0))) MB"
    } else {
      "\((megabytes / 1_024).formatted(.activityNumber(decimals: 2))) GB"
    }
  }

  static func percent(_ fraction: Double) -> String {
    "\((fraction * 100).formatted(.activityNumber(decimals: 0)))%"
  }

  static func watts(_ power: Double) -> String {
    "\(power.formatted(.activityNumber(decimals: 1))) W"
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
         .discharging(let estimate?): estimate.formatted(.displayUnits(allowed: [.hours, .minutes]))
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
