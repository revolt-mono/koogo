import AppKit
import SwiftUI

extension View {
  /// swiftui exposes neither the window nor the scroll view that hosts a view.
  package func nativeBackground(_ view: NSView) -> some View {
    background(NativeBackground(view: view).allowsHitTesting(false))
  }
}

private struct NativeBackground: NSViewRepresentable {
  let view: NSView

  func makeNSView(context _: Context) -> NSView {
    view
  }

  func updateNSView(_: NSView, context _: Context) { }
}
