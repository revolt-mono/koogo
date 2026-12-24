import SwiftUI

struct TodoInlineEditor: View {
  init(text: TodoText, onFinish: @escaping (TodoText?) -> Void) {
    self.onFinish = onFinish
    _draft = State(initialValue: text.rawValue)
  }

  let onFinish: (TodoText?) -> Void

  var body: some View {
    TodoTextInput(
      text: $draft,
      mode: .editing,
      onSubmit: submit,
      onCancel: { onFinish(nil) },
    )
    .frame(maxWidth: .infinity)
    // textkit places the baseline half a point below where swiftui draws the same label.
    .offset(y: -0.5 * panelScale)
    .onMouseDownOutside { _ in onFinish(nil) }
  }

  @Environment(\.panelScale) private var panelScale
  @State private var draft: String

  private func submit() {
    if let text = TodoText(rawValue: draft) {
      onFinish(text)
    }
  }
}
