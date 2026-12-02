import Testing

@testable import Koogo

@MainActor
struct InboxFormattingTests {
  @Test
  func `open summary lists urgent then normal then backlog`() throws {
    let model = InboxModel(defaults: try scratch.makeIsolatedDefaults())
    model.add(try todoText("later"), priority: .backlog)
    model.add(try todoText("soon"), priority: .normal)
    model.add(try todoText("now"), priority: .urgent)
    model.add(try todoText("also soon"), priority: .normal)

    #expect(model.openSummary == "1 urgent, 2 normal, 1 backlog")
  }

  @Test
  func `open summary skips completed todos and zero counts`() throws {
    let model = InboxModel(defaults: try scratch.makeIsolatedDefaults())
    model.add(try todoText("shipped"), priority: .urgent)
    model.add(try todoText("later"), priority: .backlog)
    model.add(try todoText("someday"), priority: .backlog)
    model.toggleCompleted(try #require(model.todos.first { $0.priority == .urgent }).id)

    #expect(model.openSummary == "2 backlog")
  }

  private let scratch = Scratch()

  private func todoText(_ value: String) throws -> TodoText {
    try #require(TodoText(rawValue: value))
  }
}
