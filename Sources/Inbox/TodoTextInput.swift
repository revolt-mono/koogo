import AppKit
import Carbon.HIToolbox
import PanelUI
import SwiftUI

struct TodoTextInput: NSViewRepresentable {
  enum Mode {
    case composing
    case editing

    var verticalInset: CGFloat {
      switch self {
      case .composing:
        0
      case .editing:
        2.5
      }
    }
  }

  @MainActor
  final class Coordinator: NSObject, NSTextViewDelegate {
    init(text: Binding<String>) {
      self.text = text
    }

    var text: Binding<String>

    func textDidChange(_: Notification) {
      text.wrappedValue = textView.string
    }

    fileprivate let textView = TodoTextView(usingTextLayoutManager: false)
  }

  static let maxHeight: CGFloat = 56

  @Binding var text: String

  let mode: Mode
  let onSubmit: () -> Void
  var onCancel: () -> Void = { }

  /// `Font.scaled(by:)` rounds the size, so a scaled label would wrap differently from the text view.
  static func font(scaledBy scale: CGFloat) -> NSFont {
    let base = NSFont.systemFont(ofSize: 11 * scale, weight: .medium)
    return base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: base.pointSize) } ?? base
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(text: $text)
  }

  func makeNSView(context: Context) -> NSScrollView {
    let textView = context.coordinator.textView
    textView.delegate = context.coordinator
    textView.drawsBackground = false
    textView.isRichText = false
    textView.allowsUndo = true
    textView.autoresizingMask = [.width]
    textView.maxSize = NSSize(
      width: CGFloat.greatestFiniteMagnitude,
      height: CGFloat.greatestFiniteMagnitude,
    )
    textView.textContainer?.lineFragmentPadding = 0

    let scrollView = NSScrollView()
    scrollView.drawsBackground = false
    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true
    scrollView.documentView = textView
    if mode == .editing {
      // take focus after the native context menu closes.
      Task {
        try? await Task.sleep(for: .milliseconds(50))
        scrollView.window?.makeFirstResponder(textView)
      }
    }
    return scrollView
  }

  func updateNSView(_: NSScrollView, context: Context) {
    let textView = context.coordinator.textView
    context.coordinator.text = $text
    let panelScale = context.environment.panelScale
    let font = Self.font(scaledBy: panelScale)
    if textView.font != font {
      textView.font = font
      textView.textContainerInset = NSSize(width: 0, height: mode.verticalInset * panelScale)
    }
    textView.onSubmit = onSubmit
    textView.onCancel = onCancel
    if textView.string != text {
      textView.string = text
      if let textStorage = textView.textStorage {
        textView.undoManager?.removeAllActions(withTarget: textStorage)
      }
      textView.setSelectedRange(NSRange(location: text.utf16.count, length: 0))
    }
  }

  func sizeThatFits(_ proposal: ProposedViewSize, nsView _: NSScrollView, context: Context) -> CGSize? {
    let textView = context.coordinator.textView
    guard
      mode == .editing,
      let width = proposal.width,
      width > 0,
      let layoutManager = textView.layoutManager,
      let container = textView.textContainer
    else {
      return nil
    }
    let panelScale = context.environment.panelScale
    container.size.width = width
    layoutManager.ensureLayout(for: container)
    let lineHeight = layoutManager.defaultLineHeight(for: Self.font(scaledBy: panelScale))
    let textHeight = max(layoutManager.usedRect(for: container).height, lineHeight)
    return CGSize(width: width, height: min(textHeight + mode.verticalInset * 2 * panelScale, Self.maxHeight * panelScale))
  }
}

private final class TodoTextView: NSTextView {
  var onSubmit: () -> Void = { }
  var onCancel: () -> Void = { }

  override func keyDown(with event: NSEvent) {
    guard !hasMarkedText() else {
      super.keyDown(with: event)
      return
    }

    // textkit finishes key dispatch after the handler returns.
    let modifiers = event.modifierFlags.intersection([.shift, .control, .option, .command])
    switch (event.keyCode, modifiers) {
    case (UInt16(kVK_Return), .shift),
         (UInt16(kVK_ANSI_KeypadEnter), .shift):
      insertNewlineIgnoringFieldEditor(nil)

    case (UInt16(kVK_Return), []),
         (UInt16(kVK_ANSI_KeypadEnter), []):
      Task { [onSubmit] in
        onSubmit()
      }

    case (UInt16(kVK_Escape), []):
      Task { [onCancel] in
        onCancel()
      }

    default:
      super.keyDown(with: event)
    }
  }
}
