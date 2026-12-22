import KoogoCore
import PanelUI
import SwiftUI

struct TodoPrioritySelector: View {
  @Binding var selection: TodoPriority

  var body: some View {
    HStack(spacing: 8) {
      ForEach(TodoPriority.allCases, id: \.self) { priority in
        let isSelected = selection == priority

        Button {
          selection = priority
        } label: {
          TodoPriorityOption(priority: priority, isSelected: isSelected, isScrubbing: isScrubbing)
            .motionAnimation(.spring(response: 0.42, dampingFraction: 0.86), value: isSelected)
        }
        .buttonStyle(.panel)
        .focused($focusedPriority, equals: priority)
        .accessibilityLabel(priority.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onGeometryChange(for: CGRect.self) {
          $0.frame(in: .named(Self.row))
        } action: {
          optionFrames[priority] = $0
        }
      }
    }
    .coordinateSpace(.named(Self.row))
    .simultaneousGesture(scrub)
    .onKeyPress(
      keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .home, .end],
      action: didPressKey,
    )
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Priority")
  }

  nonisolated private static let row = "TodoPrioritySelector.row"

  @FocusState private var focusedPriority: TodoPriority?
  @State private var optionFrames = EnumMap<TodoPriority, CGRect> { _ in .zero }
  @GestureState private var isScrubbing = false

  private var scrub: some Gesture {
    DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.row))
      .updating($isScrubbing) { _, isScrubbing, _ in
        isScrubbing = true
      }
      .onChanged(didScrub)
  }

  /// the option under the pointer wins, so the pressed button firing on release agrees with the scrub.
  private func didScrub(_ drag: DragGesture.Value) {
    func distance(_ frame: CGRect) -> CGFloat {
      max(frame.minX - drag.location.x, drag.location.x - frame.maxX)
    }
    if let nearest = optionFrames.entries.min(by: { distance($0.value) < distance($1.value) }) {
      selection = nearest.key
    }
  }

  private func didPressKey(_ keyPress: KeyPress) -> KeyPress.Result {
    let destination: TodoPriority
    switch keyPress.key {
    case .leftArrow,
         .upArrow:
      destination = selection.cycled(by: -1)
    case .rightArrow,
         .downArrow:
      destination = selection.cycled(by: 1)
    case .home:
      destination = TodoPriority.allCases.first!
    case .end:
      destination = TodoPriority.allCases.last!
    default:
      return .ignored
    }
    selection = destination
    focusedPriority = destination
    return .handled
  }
}

extension TodoPriority {
  fileprivate func cycled(by offset: Int) -> Self {
    let cases = Self.allCases
    let index = cases.firstIndex(of: self)!
    return cases[(index + offset + cases.count) % cases.count]
  }
}
