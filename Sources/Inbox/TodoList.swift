import PanelUI
import SwiftUI

struct TodoList: View {
  var body: some View {
    ScrollView {
      if !inboxModel.todos.isEmpty {
        PanelSection {
          TodoListHeader()
        } content: {
          LazyVStack(spacing: 10) {
            ForEach(inboxModel.todos) { todo in
              TodoRow(todo: todo, editingID: $editingID)
            }
          }
        }
      }
    }
    .panelPageScroll()
  }

  @Environment(InboxModel.self) private var inboxModel
  @State private var editingID: Todo.ID?
}

private struct TodoListHeader: View {
  var body: some View {
    HStack(spacing: 8) {
      PanelHeading("Todos", image: Image(systemName: "tray"), detail: inboxModel.openSummary)

      if inboxModel.hasCompleted {
        Button(action: inboxModel.clearCompleted) {
          Image(systemName: "trash")
            .font(.system(size: 10))
            .frame(width: 14, height: 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .tooltip("Removes completed todos")
        .accessibilityLabel("Clear done")
      }
    }
  }

  @Environment(InboxModel.self) private var inboxModel
}

private struct TodoRow: View {
  let todo: Todo

  @Binding var editingID: Todo.ID?

  var body: some View {
    let isEditing = editingID == todo.id
    HStack(alignment: .top, spacing: 6) {
      Button {
        inboxModel.toggleCompleted(todo.id)
      } label: {
        Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : todo.priority.symbolName)
          .font(.system(size: 12))
          .frame(width: 14, height: 18)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .foregroundStyle(todo.isCompleted ? .secondary : todo.priority.color)
      .accessibilityLabel(todo.isCompleted ? "Mark incomplete" : "Mark complete")
      .accessibilityValue("\(todo.priority.title) priority")

      if isEditing {
        TodoInlineEditor(text: todo.text, onFinish: finishEditing)
      } else {
        Text(todo.text.rawValue)
          .font(Font(TodoTextInput.font))
          .foregroundStyle(todo.isCompleted ? .secondary : .primary)
          .strikethrough(todo.isCompleted)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.vertical, TodoTextInput.Mode.editing.textInset.height)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(.rect)
          .onTapGesture(count: 2) {
            editingID = todo.id
          }
      }
    }
    .panelHighlight(isEditing)
    .contextMenu {
      Button("Edit") {
        editingID = todo.id
      }

      Picker(
        "Priority",
        selection: Binding(
          get: { todo.priority },
          set: { inboxModel.setPriority($0, of: todo.id) },
        ),
      ) {
        ForEach(TodoPriority.allCases, id: \.self) { priority in
          Text(priority.title)
            .tag(priority)
        }
      }
      .pickerStyle(.menu)

      Button("Delete", role: .destructive) {
        inboxModel.delete(todo.id)
      }
    }
    .panelHighlightOutset()
  }

  @Environment(InboxModel.self) private var inboxModel

  private func finishEditing(_ text: TodoText?) {
    if let text {
      inboxModel.setText(text, of: todo.id)
    }
    editingID = nil
  }
}

extension InboxModel {
  fileprivate var openSummary: String {
    let counts = TodoPriority.allCases.reversed().compactMap { priority in
      let count = todos.count { !$0.isCompleted && $0.priority == priority }
      return count > 0 ? "\(count) \(priority.title.lowercased())" : nil
    }
    return counts.isEmpty ? "No open todos" : counts.joined(separator: ", ")
  }
}
