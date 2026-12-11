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
    // the field grows into the icon gap so the text itself stays where the label was.
    .padding(.horizontal, -TodoTextInput.Mode.editing.textInset.width)
    // textkit places the baseline half a point below where swiftui draws the same label.
    .offset(y: -0.5)
    .onMouseDownOutside { _ in onFinish(nil) }
  }

  @State private var draft: String

  private func submit() {
    if let text = TodoText(rawValue: draft) {
      onFinish(text)
    }
  }
}
