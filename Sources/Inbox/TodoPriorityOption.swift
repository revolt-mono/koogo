import PanelUI
import simd
import SwiftUI

struct TodoPriorityOption: View, Animatable {
  init(priority: TodoPriority, isSelected: Bool, isScrubbing: Bool) {
    self.priority = priority
    self.isSelected = isSelected
    self.isScrubbing = isScrubbing
    progress = isSelected ? 1 : 0
  }

  let priority: TodoPriority
  let isSelected: Bool
  let isScrubbing: Bool
  var progress: CGFloat

  nonisolated var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  var body: some View {
    let iconOpacity = simd_smoothstep(0, 1, (progress - 0.2) / 0.4)

    TodoPriorityMorphLayout(progress: progress, panelScale: panelScale) {
      Capsule()
        .fill(.white.opacity(0.1 * simd_smoothstep(0, 1, progress / 0.4)))

      ZStack {
        Circle()
          .fill(.primary)
          .animation(fade) { $0.opacity(isHighlighted ? 0.36 : 0.28) }
          .opacity(1 - simd_smoothstep(0, 1, (progress - 0.25) / 0.3))

        Image(systemName: priority.symbolName)
          .scaledFont(.system(size: 11))
          .foregroundStyle(priority.color)
          .opacity(iconOpacity)
          .blur(radius: (1 - iconOpacity) * 1.5 * panelScale)
      }
      .frame(
        width: TodoPriorityMorphLayout.iconSize * panelScale,
        height: TodoPriorityMorphLayout.iconSize * panelScale,
      )
      .scaleEffect(
        simd_mix(TodoPriorityMorphLayout.dotDiameter / TodoPriorityMorphLayout.iconSize, 1, progress)
      )

      Text(priority.title)
        .scaledFont(.panelCaption)
        .tracking(-0.1 * panelScale)
        .fixedSize()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .clipped()
        .opacity(simd_smoothstep(0, 1, (progress - 0.5) / 0.45))
    }
    .background {
      Circle()
        .fill(.panelRaised)
        .frame(
          width: TodoPriorityMorphLayout.hitSize * panelScale,
          height: TodoPriorityMorphLayout.hitSize * panelScale,
        )
        .animation(fade) { $0.opacity(isHighlighted ? 1 : 0) }
        .animation(scale) { $0.scaleEffect(isHighlighted || reduceMotion ? 1 : 0.9) }
    }
    .contentShape(.capsule)
    .onPointerHover { isHovered = $0 }
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.panelScale) private var panelScale
  @State private var isHovered = false

  private var isHighlighted: Bool {
    isHovered && !isSelected && !isScrubbing
  }

  private var fade: Animation {
    .timingCurve(0.25, 0.1, 0.25, 1, duration: isHighlighted ? 0.12 : 0.16)
  }

  private var scale: Animation {
    if isHighlighted {
      .timingCurve(0.23, 1, 0.32, 1, duration: 0.12)
    } else {
      .timingCurve(0.34, 1.36, 0.64, 1, duration: 0.16)
    }
  }
}

private struct TodoPriorityMorphLayout: Layout {
  static let hitSize: CGFloat = 22
  static let dotDiameter: CGFloat = 6
  static let pillHeight: CGFloat = 22
  static let iconSize: CGFloat = 14
  static let leadingPadding: CGFloat = 6
  static let iconGap: CGFloat = 4
  static let trailingPadding: CGFloat = 8
  static let labelLeading = leadingPadding + iconSize + iconGap

  let progress: CGFloat
  let panelScale: CGFloat

  func sizeThatFits(
    proposal _: ProposedViewSize,
    subviews: Subviews,
    cache _: inout (),
  ) -> CGSize {
    CGSize(
      width: simd_mix(Self.hitSize * panelScale, pillWidth(for: subviews), progress),
      height: Self.pillHeight * panelScale,
    )
  }

  func placeSubviews(
    in bounds: CGRect,
    proposal _: ProposedViewSize,
    subviews: Subviews,
    cache _: inout (),
  ) {
    let surfaceSize = CGSize(
      width: simd_mix(Self.dotDiameter * panelScale, pillWidth(for: subviews), progress),
      height: simd_mix(Self.dotDiameter, Self.pillHeight, progress) * panelScale,
    )
    let surface = CGRect(
      origin: CGPoint(
        x: bounds.minX + (Self.hitSize - Self.dotDiameter) * panelScale * (1 - progress) / 2,
        y: bounds.midY - surfaceSize.height / 2,
      ),
      size: surfaceSize,
    )
    subviews[0].place(at: surface.origin, proposal: ProposedViewSize(surface.size))

    subviews[1].place(
      at: CGPoint(
        x: surface.minX
          + simd_mix(Self.dotDiameter / 2, Self.leadingPadding + Self.iconSize / 2, progress) * panelScale,
        y: surface.midY,
      ),
      anchor: .center,
      proposal: ProposedViewSize(width: Self.iconSize * panelScale, height: Self.iconSize * panelScale),
    )

    let labelX = surface.minX + simd_mix(Self.dotDiameter / 2, Self.labelLeading, progress) * panelScale
    subviews[2].place(
      at: CGPoint(x: labelX, y: surface.minY),
      proposal: ProposedViewSize(width: surface.maxX - labelX, height: surface.height),
    )
  }

  private func pillWidth(for subviews: Subviews) -> CGFloat {
    (Self.labelLeading + Self.trailingPadding) * panelScale + subviews[2].sizeThatFits(.unspecified).width
  }
}
