import PanelUI
import SwiftUI

package struct ActivityPage: View {
  package init(isShown: Bool) {
    self.isShown = isShown
  }

  package var body: some View {
    PanelPageContent(value: activityModel.latest, loadingText: "Sampling…") { sample in
      ScrollView {
        VStack(alignment: .leading, spacing: PanelLayout.sectionGap * panelScale) {
          HStack(alignment: .top, spacing: PanelLayout.gap * panelScale) {
            CPUSection(load: sample.cpu, cores: sample.cores, trend: activityModel.cpuTrend)

            if let gpu = sample.gpu {
              GPUSection(load: gpu, trend: activityModel.gpuTrend)
            }
          }

          MemorySection(usage: sample.memory)

          if let battery = sample.battery {
            BatterySection(state: battery)
          }

          AppProcessList(groups: sample.processes, sampledAt: sample.taken)
        }
      }
      .panelPageScroll()
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .task(id: isShown) {
      guard isShown else { return }
      await activityModel.monitor()
    }
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(ActivityModel.self) private var activityModel

  private let isShown: Bool
}

private struct CPUSection: View {
  let load: CPULoad
  let cores: CPUCores
  let trend: [Double]

  var body: some View {
    ActivityLoadSection(
      title: "CPU",
      systemImage: "cpu",
      hardware: cores.summary,
      load: load.total,
      details: [
        "User": Measure.percent(load.user),
        "System": Measure.percent(load.system),
      ],
      trend: trend,
    )
  }
}

private struct GPUSection: View {
  let load: GPULoad
  let trend: [Double]

  var body: some View {
    ActivityLoadSection(
      title: "GPU",
      systemImage: "cube",
      hardware: load.name,
      load: load.utilization,
      details: [
        "Render": Measure.percent(load.renderer),
        "Tile": Measure.percent(load.tiler),
      ],
      trend: trend,
    )
  }
}

private struct MemorySection: View {
  let usage: MemoryUsage

  var body: some View {
    ActivityMeterSection(
      title: "Memory",
      systemImage: "memorychip",
      summary: "\(usage.total >> 30) GB",
      label: "Used",
      value: Measure.bytes(usage.used),
      share: Double(usage.used) / Double(usage.total),
      details: [
        "App": Measure.bytes(usage.app),
        "Wired": Measure.bytes(usage.wired),
        "Compressed": Measure.bytes(usage.compressed),
      ],
    )
  }
}

private struct BatterySection: View {
  let state: BatteryState

  var body: some View {
    let supply = state.supply.detail
    ActivityMeterSection(
      title: "Battery",
      systemImage: "battery.75percent",
      summary: "\(state.cycles) \(state.cycles == 1 ? "cycle" : "cycles")",
      label: "Charge",
      value: Measure.percent(state.charge),
      share: state.charge,
      details: [
        supply.label: supply.value,
        "Draw": state.draw.map(Measure.watts) ?? "—",
        "Health": Measure.percent(state.health),
      ],
    )
  }
}

extension CPUCores {
  fileprivate var summary: String {
    switch self {
    case .uniform(let count): "\(count) cores"
    case .hybrid(let performance, let efficiency): "\(performance)P · \(efficiency)E"
    }
  }
}

extension BatteryState.Supply {
  fileprivate var detail: (label: String, value: String) {
    let hoursAndMinutes = Duration.UnitsFormatStyle.displayUnits(allowed: [.hours, .minutes])
    return switch self {
    case .charging(let estimate?): ("To full", estimate.formatted(hoursAndMinutes))
    case .discharging(let estimate?): ("Time left", estimate.formatted(hoursAndMinutes))
    case .charging(nil): ("Power", "Charging")
    case .external: ("Power", "Adapter")
    case .discharging(nil): ("Power", "Battery")
    }
  }
}
