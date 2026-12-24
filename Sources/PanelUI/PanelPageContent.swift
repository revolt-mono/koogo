import Shimmer
import SwiftUI

package struct PanelPageContent<Value, Content: View>: View {
  package init(value: Value?, loadingText: String, @ContentBuilder content: @escaping (Value) -> Content) {
    self.value = value
    self.loadingText = loadingText
    self.content = content
  }

  package var body: some View {
    ZStack(alignment: .top) {
      Group {
        if let value {
          content(value)
        } else {
          LoadingLabel(text: loadingText)
        }
      }
      .transition(BlurFade())
    }
    .motionAnimation(.smooth(duration: 0.35), value: value != nil)
  }

  private let value: Value?
  private let loadingText: String
  private let content: (Value) -> Content
}

private struct BlurFade: Transition {
  func body(content: Content, phase: TransitionPhase) -> some View {
    content
      .blur(radius: phase.isIdentity ? 0 : 8)
      .opacity(phase.isIdentity ? 1 : 0)
  }
}

private struct LoadingLabel: View {
  let text: String

  var body: some View {
    Text(text)
      .scaledFont(.panelTitle)
      .foregroundStyle(.secondary)
      .shimmering(active: !reduceMotion && isOnScreen)
      .onScrollVisibilityChange(threshold: 0.1) { isVisible in
        isOnScreen = isVisible
      }
      .frame(maxWidth: .infinity, minHeight: 96 * panelScale)
      .padding(.horizontal, PanelLayout.inset * panelScale)
      .padding(.vertical, 24 * panelScale)
  }

  @Environment(\.panelScale) private var panelScale
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isOnScreen = true
}
