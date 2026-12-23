import AppKit
import PanelUI
import SwiftUI
import Testing

@MainActor
struct PanelPageContentTests {
  @Test
  func `loaded content enters at full size so its scroller stays still`() throws {
    let host = NSHostingView(rootView: page(value: nil))
    host.layoutSubtreeIfNeeded()
    host.rootView = page(value: 1)
    host.layoutSubtreeIfNeeded()

    let scroll = try #require(host.firstDescendant(NSScrollView.self))
    #expect(scroll.convert(scroll.bounds, to: host).size == CGSize(width: 320, height: 300))
  }

  private func page(value: Int?) -> some View {
    PanelPageContent(value: value, loadingText: "Loading…") { _ in
      ScrollView {
        Color.clear
      }
      .frame(width: 320, height: 300)
    }
  }
}
