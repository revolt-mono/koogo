import PanelUI
import simd
import SwiftUI

struct TodoPriorityButtonStyle: ButtonStyle {
  let priority: TodoPriority
  let isSelected: Bool
  let isScrubbing: Bool

  func makeBody(configuration: Configuration) -> some View {
    TodoPriorityOption(
      priority: priority,
      configuration: configuration,
      isSelected: isSelected,
      isScrubbing: isScrubbing,
    )
    .motionAnimation(.spring(response: 0.42, dampingFraction: 0.86), value: isSelected)
  }
}

private struct TodoPriorityOption: View, Animatable {
  init(priority: TodoPriority, configuration: ButtonStyleConfiguration, isSelected: Bool, isScrubbing: Bool) {
    self.priority = priority
    self.configuration = configuration
    self.isSelected = isSelected
    self.isScrubbing = isScrubbing
    progress = isSelected ? 1 : 0
  }

  let priority: TodoPriority
  let configuration: ButtonStyleConfiguration
  let isSelected: Bool
  let isScrubbing: Bool
  var progress: CGFloat

  nonisolated var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  var body: some View {
    let iconOpacity = simd_smoothstep(0, 1, (progress - 0.2) / 0.4)

    TodoPriorityMorphLayout(progress: progress) {
      Capsule()
        .fill(.white.opacity(0.1 * simd_smoothstep(0, 1, progress / 0.4)))

      ZStack {
        Circle()
          .fill(.primary)
          .animation(fade) { $0.opacity(isHighlighted ? 0.36 : 0.28) }
          .animation(scale) { $0.scaleEffect(isPressed && !reduceMotion ? 0.85 : 1) }
          .opacity(1 - simd_smoothstep(0, 1, (progress - 0.25) / 0.3))

        Image(systemName: priority.symbolName)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(priority.color)
          .opacity(iconOpacity)
          .blur(radius: (1 - iconOpacity) * 1.5)
      }
      .frame(width: TodoPriorityMorphLayout.iconSize, height: TodoPriorityMorphLayout.iconSize)
      .scaleEffect(
        simd_mix(TodoPriorityMorphLayout.dotDiameter / TodoPriorityMorphLayout.iconSize, 1, progress)
      )

      configuration.label
        .font(.system(size: 10, weight: .medium))
        .tracking(-0.1)
        .fixedSize()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .clipped()
        .opacity(simd_smoothstep(0, 1, (progress - 0.5) / 0.45))
    }
    .background {
      Circle()
        .fill(.panelRaised)
        .frame(width: TodoPriorityMorphLayout.hitSize, height: TodoPriorityMorphLayout.hitSize)
        .animation(fade) { $0.opacity(isHighlighted ? 1 : 0) }
        .animation(scale) {
          $0.scaleEffect(feedbackScale)
        }
    }
    .contentShape(.capsule)
    .onPointerHover { isHovered = $0 }
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isHovered = false

  private var showsFeedback: Bool {
    !isSelected && !isScrubbing
  }

  private var isPressed: Bool {
    showsFeedback && configuration.isPressed
  }

  private var isHighlighted: Bool {
    showsFeedback && (isHovered || configuration.isPressed)
  }

  private var feedbackScale: CGFloat {
    if reduceMotion {
      1
    } else if isPressed {
      0.94
    } else if isHighlighted {
      1
    } else {
      0.9
    }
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

  func sizeThatFits(
    proposal _: ProposedViewSize,
    subviews: Subviews,
    cache _: inout (),
  ) -> CGSize {
    CGSize(
      width: simd_mix(Self.hitSize, pillWidth(for: subviews), progress),
      height: Self.pillHeight,
    )
  }

  func placeSubviews(
    in bounds: CGRect,
    proposal _: ProposedViewSize,
    subviews: Subviews,
    cache _: inout (),
  ) {
    let surfaceSize = CGSize(
      width: simd_mix(Self.dotDiameter, pillWidth(for: subviews), progress),
      height: simd_mix(Self.dotDiameter, Self.pillHeight, progress),
    )
    let surface = CGRect(
      origin: CGPoint(
        x: bounds.minX + (Self.hitSize - Self.dotDiameter) * (1 - progress) / 2,
        y: bounds.midY - surfaceSize.height / 2,
      ),
      size: surfaceSize,
    )
    subviews[0].place(at: surface.origin, proposal: ProposedViewSize(surface.size))

    subviews[1].place(
      at: CGPoint(
        x: surface.minX + simd_mix(Self.dotDiameter / 2, Self.leadingPadding + Self.iconSize / 2, progress),
        y: surface.midY,
      ),
      anchor: .center,
      proposal: ProposedViewSize(width: Self.iconSize, height: Self.iconSize),
    )

    let labelX = surface.minX + simd_mix(Self.dotDiameter / 2, Self.labelLeading, progress)
    subviews[2].place(
      at: CGPoint(x: labelX, y: surface.minY),
      proposal: ProposedViewSize(width: surface.maxX - labelX, height: surface.height),
    )
  }

  private func pillWidth(for subviews: Subviews) -> CGFloat {
    Self.labelLeading + subviews[2].sizeThatFits(.unspecified).width + Self.trailingPadding
  }
}
