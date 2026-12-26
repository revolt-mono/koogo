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
      input.keyDown(
        with: try #require(
          NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "\r",
            charactersIgnoringModifiers: "\r",
            isARepeat: false,
            keyCode: UInt16(kVK_Return),
          )
        )
      )
      try await Poll.until { input.string.isEmpty }
      try #require(inbox.todos.map(\.text.rawValue) == ["submitted todo"])

      input.insertText("new", replacementRange: input.selectedRange())
      let undoManager = try #require(input.undoManager)
      while undoManager.canUndo {
        undoManager.undo()
      }
      #expect(input.string.isEmpty)
    }
  }
}
