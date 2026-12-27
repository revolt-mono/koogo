import AppKit
import Carbon.HIToolbox
import SwiftUI
import Testing

@testable import Inbox

struct TodoTextInputTests {
  @Test
  func `undo after submitting removes only the new draft`() async {
    await #expect(processExitsWith: .success) { @MainActor in
      let scratch = Scratch()
      let inbox = InboxModel(defaults: try scratch.makeIsolatedDefaults())
      let window = NSWindow.offscreen(
        hosting: TodoComposer().environment(inbox),
        size: CGSize(width: 320, height: 144),
      )
      let input = try #require(window.contentView?.firstDescendant(NSTextView.self))
      try #require(window.makeFirstResponder(input))
      input.insertText("submitted todo", replacementRange: input.selectedRange())
      input.keyDown(with: try window.keyDown(kVK_Return))
      try await Poll.until { input.string.isEmpty }
      try #require(inbox.todos.map(\.text.rawValue) == ["submitted todo"])

      input.insertText("new", replacementRange: input.selectedRange())
      let undoManager = try #require(input.undoManager)
      undoManager.undo()
      #expect(!undoManager.canUndo)
      #expect(input.string.isEmpty)
    }
  }

  @Test @MainActor
  func `return during input method composition saves nothing`() async throws {
    var finished = [TodoText?]()
    let window = try editorWindow { finished.append($0) }
    let input = try #require(window.contentView?.firstDescendant(NSTextView.self))
    // an unfocused text view passes the key to the window, which beeps.
    try #require(window.makeFirstResponder(input))
    input.setMarkedText(
      "牛奶",
      selectedRange: NSRange(location: 2, length: 0),
      replacementRange: input.selectedRange(),
    )

    input.keyDown(with: try window.keyDown(kVK_Return))
    input.unmarkText()
    input.keyDown(with: try window.keyDown(kVK_Escape))

    try await Poll.until { !finished.isEmpty }
    #expect(finished == [nil])
  }

  @Test @MainActor
  func `editing saves nonblank text on return and discards on escape`() async throws {
    var finished = [TodoText?]()
    let window = try editorWindow { finished.append($0) }
    let input = try #require(window.contentView?.firstDescendant(NSTextView.self))
    #expect(input.string == "original")

    input.insertText(" ", replacementRange: NSRange(location: 0, length: input.string.utf16.count))
    for key in [kVK_Return, kVK_Escape] {
      input.keyDown(with: try window.keyDown(key))
    }
    try await Poll.until { !finished.isEmpty }
    #expect(finished == [nil])

    input.insertText("updated", replacementRange: input.selectedRange())
    input.keyDown(with: try window.keyDown(kVK_Return))
    try await Poll.until { finished.count > 1 }
    #expect(finished == [nil, TodoText(rawValue: "updated")])
  }

  @MainActor
  private func editorWindow(onFinish: @escaping (TodoText?) -> Void) throws -> NSWindow {
    let original = try #require(TodoText(rawValue: "original"))
    return .offscreen(
      hosting: TodoInlineEditor(text: original, onFinish: onFinish),
      size: CGSize(width: 320, height: 40),
    )
  }
}

extension NSWindow {
  fileprivate func keyDown(_ keyCode: Int) throws -> NSEvent {
    let characters = keyCode == kVK_Escape ? "\u{1B}" : "\r"
    return try #require(
      NSEvent.keyEvent(
        with: .keyDown,
        location: .zero,
        modifierFlags: [],
        timestamp: 0,
        windowNumber: windowNumber,
        context: nil,
        characters: characters,
        charactersIgnoringModifiers: characters,
        isARepeat: false,
        keyCode: UInt16(keyCode),
      )
    )
  }
}
