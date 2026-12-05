import Foundation
import Testing

@testable import Koogo

@MainActor
struct InboxModelTests {
  @Test
  func `edits and a delete persist across model instances`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let model = InboxModel(defaults: defaults)
    model.add(try todoText("first"), priority: .normal)
    model.add(try todoText("second"), priority: .backlog)
    let first = try #require(model.todos.last)
    let updatedText = try todoText("updated")
    model.toggleCompleted(first.id)
    model.setPriority(.urgent, of: first.id)
    model.setText(updatedText, of: first.id)
    model.delete(try #require(model.todos.first).id)

    let expected = [Todo(id: first.id, text: updatedText, priority: .urgent, isCompleted: true)]
    #expect(model.todos == expected)
    #expect(InboxModel(defaults: defaults).todos == expected)
  }

  @Test
  func `a blank saved todo leaves the others in place`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let model = InboxModel(defaults: defaults)
    model.add(try todoText("keep"), priority: .normal)
    let saved = try #require(defaults.data(forKey: "inbox-todo-items"))
    var items = try #require(PropertyListSerialization.propertyList(from: saved, format: nil) as? [[String: Any]])
    var broken = items[0]
    broken["id"] = UUID().uuidString
    broken["text"] = " \n "
    items.append(broken)
    defaults.set(
      try PropertyListSerialization.data(fromPropertyList: items, format: .binary, options: 0),
      forKey: "inbox-todo-items",
    )

    #expect(InboxModel(defaults: defaults).todos == model.todos)
  }

  private let scratch = Scratch()

  private func todoText(_ value: String) throws -> TodoText {
    try #require(TodoText(rawValue: value))
  }
}
