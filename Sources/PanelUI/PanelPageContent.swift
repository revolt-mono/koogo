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
      if let value {
        content(value)
          .transition(.blurReplace)
      } else {
        LoadingLabel(text: loadingText)
          .transition(.blurReplace)
      }
    }
    .motionAnimation(.smooth(duration: 0.35), value: value != nil)
  }

  private let value: Value?
  private let loadingText: String
  private let content: (Value) -> Content
}

private struct LoadingLabel: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.system(size: 12, weight: .bold))
      .foregroundStyle(.secondary)
      .shimmering(active: !reduceMotion && isOnScreen)
      .onScrollVisibilityChange(threshold: 0.1) { isVisible in
        isOnScreen = isVisible
      }
      .frame(maxWidth: .infinity, minHeight: 96)
      .padding(.horizontal, PanelLayout.inset)
      .padding(.vertical, 24)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isOnScreen = true
}
