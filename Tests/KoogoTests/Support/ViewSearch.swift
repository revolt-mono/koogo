import AppKit

extension NSView {
  func firstDescendant<View: NSView>(_ type: View.Type) -> View? {
    subviews.lazy.compactMap { $0 as? View ?? $0.firstDescendant(type) }.first
  }
}
