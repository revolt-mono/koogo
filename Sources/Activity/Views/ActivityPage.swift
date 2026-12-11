import PanelUI
import SwiftUI

package struct ActivityPage: View {
  package init(isShown: Bool) {
    self.isShown = isShown
  }

  package var body: some View {
    PanelPageContent(value: activityModel.latest, loadingText: "Sampling…") { sample in
      ScrollView {
        VStack(alignment: .leading, spacing: PanelLayout.gap) {
          HStack(alignment: .top, spacing: PanelLayout.gap) {
            CPUSection(load: sample.cpu, cores: sample.cores, trend: activityModel.cpuTrend)

            if let gpu = sample.gpu {
              GPUSection(load: gpu, trend: activityModel.gpuTrend)
            }
          }

          MemorySection(usage: sample.memory)

          if let battery = sample.battery {
            BatterySection(state: battery, drawTrend: activityModel.drawTrend)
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
    ActivityLoadTile(
      title: "CPU",
      subtitle: cores.summary,
      headline: Measure(fraction: load.total),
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
    ActivityLoadTile(
      title: "GPU",
      subtitle: load.name,
      headline: Measure(fraction: load.utilization),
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
    PanelSection(
      "Memory",
      subtitle: "\(Measure(bytes: usage.used).text) of \(Measure(bytes: usage.total).text)",
    ) {
      VStack(spacing: 12) {
        ActivityDetails(details: [
          "App": Measure(bytes: usage.app).text,
          "Wired": Measure(bytes: usage.wired).text,
          "Compressed": Measure(bytes: usage.compressed).text,
        ])

        let share = Double(usage.used) / Double(usage.total)
        ProgressView(value: share)
          .progressViewStyle(.panel)
          .accessibilityLabel("Memory in use")
          .accessibilityValue(Measure(fraction: share).text)
      }
    }
  }
}

private struct BatterySection: View {
  let state: BatteryState
  let drawTrend: [Double]

  var body: some View {
    PanelSection("Battery", subtitle: state.supply.summary) {
      VStack(spacing: 12) {
        HStack(spacing: 12) {
          ActivityHeadline(measure: Measure(fraction: state.charge))

          ActivityDetails(details: [
            "Draw": state.draw.map { Measure(watts: $0).text } ?? "–",
            "Health": Measure(fraction: state.health).text,
            "Cycles": "\(state.cycles)",
          ])
        }

        if !drawTrend.isEmpty {
          ActivityTrendChart(trend: drawTrend)
        }
      }
    }
  }
}
