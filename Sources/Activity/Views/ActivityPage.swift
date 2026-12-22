import PanelUI
import SwiftUI

package struct ActivityPage: View {
  package init(isShown: Bool) {
    self.isShown = isShown
  }

  package var body: some View {
    PanelPageContent(value: activityModel.latest, loadingText: "Sampling…") { sample in
      ScrollView {
        VStack(alignment: .leading, spacing: PanelLayout.sectionGap) {
          HStack(alignment: .top, spacing: PanelLayout.gap) {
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
        "User": Measure(fraction: load.user).text,
        "System": Measure(fraction: load.system).text,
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
        "Render": Measure(fraction: load.renderer).text,
        "Tile": Measure(fraction: load.tiler).text,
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
      value: Measure(bytes: usage.used).text,
      share: Double(usage.used) / Double(usage.total),
      details: [
        "App": Measure(bytes: usage.app).text,
        "Wired": Measure(bytes: usage.wired).text,
        "Compressed": Measure(bytes: usage.compressed).text,
      ],
    )
  }
}

private struct BatterySection: View {
  let state: BatteryState

  var body: some View {
    ActivityMeterSection(
      title: "Battery",
      systemImage: "battery.75percent",
      summary: "\(state.cycles) \(state.cycles == 1 ? "cycle" : "cycles")",
      label: "Charge",
      value: Measure(fraction: state.charge).text,
      share: state.charge,
      details: [
        state.supply.label: state.supply.value,
        "Draw": state.draw.map { Measure(watts: $0).text } ?? "—",
        "Health": Measure(fraction: state.health).text,
      ],
    )
  }
}

private struct ActivityMeterSection: View {
  let title: String
  let systemImage: String
  let summary: String
  let label: String
  let value: String
  let share: Double
  let details: KeyValuePairs<String, String>

  var body: some View {
    PanelSection(title, systemImage: systemImage, detail: summary) {
      VStack(spacing: 12) {
        VStack(spacing: 4) {
          PanelMeterLabel(label, value: value)

          ProgressView(value: share)
            .progressViewStyle(.panel)
            .accessibilityLabel("\(title) \(label.lowercased())")
            .accessibilityValue(Measure(fraction: share).text)
        }

        ActivityDetails(details: details)
      }
    }
  }
}
