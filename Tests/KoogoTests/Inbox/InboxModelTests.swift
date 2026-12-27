import Foundation
import Testing

@testable import Inbox

@MainActor
struct InboxModelTests {
  @Test
  func `edits and removals persist across model instances`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let model = InboxModel(defaults: defaults)
    for text in ["done", "deleted", "first", "second"] {
      model.add(try todoText(text), priority: .normal)
    }
    let ids = Dictionary(uniqueKeysWithValues: model.todos.map { ($0.text.rawValue, $0.id) })
    let first = try #require(ids["first"])
    let second = try #require(ids["second"])
    let updatedText = try todoText("updated")

    model.setPriority(.urgent, of: first)
    model.setText(updatedText, of: first)
    model.delete(try #require(ids["deleted"]))
    model.toggleCompleted(try #require(ids["done"]))
    model.clearCompleted()
    model.toggleCompleted(first)

    let expected = [
      Todo(id: second, text: try todoText("second"), priority: .normal),
      Todo(id: first, text: updatedText, priority: .urgent, isCompleted: true),
    ]
    #expect(model.todos == expected)
    #expect(InboxModel(defaults: defaults).todos == expected)
  }

  @Test
  func `todos keep their stored shape and a blank one is dropped alone`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let ids = [UUID(), UUID(), UUID()]
    let stored: [[String: Any]] = [
      ["id": ids[0].uuidString, "text": "ship it", "priority": "urgent", "isCompleted": true],
      ["id": ids[1].uuidString, "text": " \n ", "priority": "normal", "isCompleted": false],
      ["id": ids[2].uuidString, "text": "  write tests\n", "priority": "backlog", "isCompleted": false],
    ]
    try defaults.setPropertyList(stored, forKey: "inbox-todo-items")

    #expect(
      InboxModel(defaults: defaults).todos == [
        Todo(id: ids[0], text: try todoText("ship it"), priority: .urgent, isCompleted: true),
        Todo(id: ids[2], text: try todoText("write tests"), priority: .backlog),
      ]
    )
  }

  private let scratch = Scratch()

  private func todoText(_ value: String) throws -> TodoText {
    try #require(TodoText(rawValue: value))
  }
}
