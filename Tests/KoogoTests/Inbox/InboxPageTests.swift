import AppKit
import Inbox
import SwiftUI
import Testing

@MainActor
struct InboxPageTests {
  @Test
  func `resizing the page keeps the insertion point`() throws {
    let inbox = InboxModel(defaults: try scratch.makeIsolatedDefaults())
    let window = NSWindow.offscreen(
      hosting: InboxPage().environment(inbox),
      size: CGSize(width: 320, height: 144),
    )
    let input = try #require(window.contentView.flatMap(editor))
    try #require(window.makeFirstResponder(input))
    input.insertText("one three", replacementRange: NSRange(location: 0, length: 0))
    input.setSelectedRange(NSRange(location: 4, length: 0))

    window.setContentSize(NSSize(width: 320, height: 339))
    window.contentView?.layoutSubtreeIfNeeded()
    let focused = try #require(window.firstResponder as? NSTextView)
    focused.insertText("two ", replacementRange: focused.selectedRange())
    #expect(focused.string == "one two three")
  }

  private let scratch = Scratch()

  private func editor(in view: NSView) -> NSTextView? {
    view as? NSTextView ?? view.subviews.lazy.compactMap(editor).first
  }
}
