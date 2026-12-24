import AppKit
import PanelUI
import SwiftUI

struct AppProcessList: View {
  let groups: [AppProcessGroup]
  let sampledAt: SuspendingClock.Instant

  var body: some View {
    PanelSection("Processes", systemImage: "square.stack") {
      LazyVStack(spacing: 10 * panelScale) {
        ForEach(hoverOrderedGroups) { group in
          AppProcessRow(group: group, sampledAt: sampledAt, isExpanded: expanded.contains(group.id)) {
            expanded.formSymmetricDifference([group.id])
          }
        }
      }
      .onPointerHover { isInside in
        hoverPinnedOrder = isInside ? groups.map(\.id) : nil
      }
    }
  }

  @Environment(\.panelScale) private var panelScale
  @State private var hoverPinnedOrder: [pid_t]?
  @State private var expanded = Set<pid_t>()

  private var hoverOrderedGroups: [AppProcessGroup] {
    guard let hoverPinnedOrder else { return groups }
    let rank = Dictionary(uniqueKeysWithValues: zip(hoverPinnedOrder, 0...))
    return groups.sorted { (rank[$0.id] ?? .max) < (rank[$1.id] ?? .max) }
  }
}

private struct AppProcessRow: View {
  let group: AppProcessGroup
  let sampledAt: SuspendingClock.Instant
  let isExpanded: Bool
  let toggle: () -> Void

  var body: some View {
    let summary = AppProcessSummary(
      name: group.name,
      iconPath: group.iconPath,
      processCount: group.members.count,
      footprint: Measure.bytes(group.footprint),
      load: "\(Measure.percent(group.cpu)) CPU, \(Measure.percent(group.gpu)) GPU",
      disclosure: disclosure,
      panelScale: panelScale,
    )
    .padding(.trailing, Self.quitWidth * panelScale)

    VStack(alignment: .leading, spacing: 4 * panelScale) {
      Group {
        if disclosure == .leaf {
          summary
        } else {
          AppProcessToggle(summary: summary, isExpanded: isExpanded, action: toggle)
        }
      }
      .overlay(alignment: .trailing) {
        Button(action: quit) {
          Image(systemName: "xmark.circle.fill")
            .scaledFont(.system(size: 10))
            .foregroundStyle(isQuitHovered ? .primary : .tertiary)
            .frame(width: 12 * panelScale)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.panel)
        .disabled(isQuitting)
        .onPointerHover { isQuitHovered = $0 }
        .accessibilityLabel("Quit \(group.name)")
      }

      if disclosure == .expanded {
        AppProcessTree(members: group.members)
          .padding(.leading, 28 * panelScale)
          .padding(.trailing, Self.quitWidth * panelScale)
      }
    }
    .scaledFont(.panelCaption)
    .lineLimit(1)
    .opacity(isQuitting ? 0.4 : 1)
    .motionAnimation(.easeOut(duration: 0.2), value: isQuitting)
    .onChange(of: sampledAt) { didSample() }
  }

  private static let quitWidth: CGFloat = 20

  @Environment(\.panelScale) private var panelScale
  @State private var isQuitHovered = false
  @State private var quittingProcessCount: Int?

  private var isQuitting: Bool {
    quittingProcessCount != nil
  }

  private var disclosure: ProcessTreeDisclosure {
    guard group.members.count > 1 else { return .leaf }
    return isExpanded ? .expanded : .collapsed
  }

  private func quit() {
    quittingProcessCount = group.members.count
    group.forceTerminate()
  }

  private func didSample() {
    guard let quittingProcessCount else { return }
    self.quittingProcessCount = group.members.count < quittingProcessCount ? group.members.count : nil
  }
}

private enum ProcessTreeDisclosure {
  case leaf
  case collapsed
  case expanded
}

private struct AppProcessToggle<Summary: View>: View {
  let summary: Summary
  let isExpanded: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      summary.panelHighlight(isHovered)
    }
    .buttonStyle(.panel)
    .onPointerHover { isHovered = $0 }
    .panelHighlightOutset()
    .accessibilityHint(isExpanded ? "Collapses the process tree" : "Expands the process tree")
  }

  @State private var isHovered = false
}

private struct AppProcessSummary: View, Equatable {
  let name: String
  let iconPath: String
  let processCount: Int
  let footprint: String
  let load: String
  let disclosure: ProcessTreeDisclosure
  let panelScale: CGFloat

  var body: some View {
    HStack(spacing: 8 * panelScale) {
      AppIcon(path: iconPath)

      VStack(alignment: .leading, spacing: 2 * panelScale) {
        Text(name)
          .scaledFont(.panelTitle)

        HStack(spacing: 4 * panelScale) {
          Text("^[\(processCount) process](inflect: true)")

          if disclosure != .leaf {
            Image(systemName: "chevron.right")
              .scaledFont(.system(size: 7, weight: .semibold))
              .rotationEffect(.degrees(disclosure == .expanded ? 90 : 0))
              .accessibilityHidden(true)
          }
        }
        .foregroundStyle(.secondary)
      }

      Spacer(minLength: 12 * panelScale)

      VStack(alignment: .trailing, spacing: 2 * panelScale) {
        Text(footprint)
          .scaledFont(.panelTitle)

        Text(load)
          .foregroundStyle(.secondary)
      }
      .monospacedDigit()
      .layoutPriority(1)
    }
  }
}

private struct AppIcon: View {
  let path: String

  var body: some View {
    Image(nsImage: NSWorkspace.shared.icon(forFile: path))
      .resizable()
      .frame(width: 20 * panelScale, height: 20 * panelScale)
      .accessibilityHidden(true)
  }

  @Environment(\.panelScale) private var panelScale
}
