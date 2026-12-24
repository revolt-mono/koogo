import PanelUI
import SwiftUI

struct TodoComposer: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 8 * panelScale) {
      TodoTextInput(text: $draft, mode: .composing, onSubmit: submit)
        .frame(maxWidth: .infinity)
        .frame(height: 40 * panelScale)
        .overlay(alignment: .topLeading) {
          Text("Add a todo…")
            .font(Font(TodoTextInput.font(scaledBy: panelScale)))
            .foregroundStyle(.tertiary)
            .opacity(draft.isEmpty ? 1 : 0)
            .allowsHitTesting(false)
        }

      HStack(spacing: 8 * panelScale) {
        TodoPrioritySelector(selection: $priority)

        Spacer(minLength: 8 * panelScale)

        Button(action: submit) {
          Image(systemName: "arrow.up")
            .scaledFont(.system(size: 8, weight: .bold))
            .foregroundStyle(text == nil ? .secondary : .primary)
            .frame(width: 28 * panelScale, height: 22 * panelScale)
            .contentShape(.capsule)
            .glassEffect(text == nil ? .regular : .regular.tint(.accentColor).interactive(), in: .capsule)
        }
        .buttonStyle(.panel)
        .disabled(text == nil)
        .accessibilityLabel("Add todo")
      }
    }
    .panelCard()
    .onMouseDownOutside { $0.window?.makeFirstResponder(nil) }
  }

  @Environment(\.panelScale) private var panelScale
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
