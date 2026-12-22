import PanelUI
import SwiftUI

struct TodoComposer: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      TodoTextInput(text: $draft, mode: .composing, onSubmit: submit)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
        .overlay(alignment: .topLeading) {
          Text("Add a todo…")
            .font(Font(TodoTextInput.font))
            .foregroundStyle(.tertiary)
            .opacity(draft.isEmpty ? 1 : 0)
            .allowsHitTesting(false)
        }

      HStack(spacing: 8) {
        TodoPrioritySelector(selection: $priority)

        Spacer(minLength: 8)

        Button(action: submit) {
          Image(systemName: "arrow.up")
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(text == nil ? .secondary : .primary)
            .frame(width: 28, height: 22)
            .contentShape(.capsule)
            .glassEffect(.regular.interactive(text != nil), in: .capsule)
        }
        .buttonStyle(.plain)
        .disabled(text == nil)
        .accessibilityLabel("Add todo")
      }
    }
    .panelCard()
    .onMouseDownOutside { $0.window?.makeFirstResponder(nil) }
  }

  @Environment(InboxModel.self) private var inboxModel
  @State private var draft = ""
  @State private var priority = TodoPriority.normal

  private var text: TodoText? {
    TodoText(rawValue: draft)
  }

  private func submit() {
    guard let text else {
      return
    }
    inboxModel.add(text, priority: priority)
    draft = ""
    priority = .normal
  }
}
