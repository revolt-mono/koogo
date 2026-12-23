import Activity
import AppKit
import Inbox
import PanelUI
import SwiftUI

private enum PanelPage: Int, CaseIterable {
  case usage
  case activity
  case inbox

  var accessibilityLabel: String {
    switch self {
    case .usage: "Usage"
    case .activity: "Activity"
    case .inbox: "Inbox"
    }
  }
}

struct PanelPager: View {
  var body: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: 0) {
        ForEach(PanelPage.allCases, id: \.self) { page in
          Group {
            switch page {
            case .usage:
              UsagePage(isShown: shown == .usage)

            case .activity:
              ActivityPage(isShown: shown == .activity)

            case .inbox:
              InboxPage()
            }
          }
          .frame(idealHeight: page == .usage ? nil : 0)
          .frame(width: PanelLayout.width)
        }
      }
      .scrollTargetLayout()
      .nativeBackground(pagesView)
    }
    .scrollTargetBehavior(.paging)
    .scrollPosition(id: Binding($shown))
    .scrollIndicators(.never, axes: .horizontal)
    .overlay(alignment: .bottom) {
      PanelPageIndicator(shown: shown, onSelect: show)
        .padding(.bottom, 6)
    }
    .onLocalEvent(.scrollWheel, perform: didScrollWheel)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @State private var shown = PanelPage.usage
  @State private var pagesView = NSView()

  private func show(_ page: PanelPage) {
    withTransaction(\.disablesAnimations, true) {
      shown = page
    }
    if !reduceMotion {
      slide(to: page)
    }
  }

  /// render-server translation avoids swiftui laying out every page on each animation frame.
  private func slide(to page: PanelPage) {
    guard let clip = pagesView.enclosingScrollView?.contentView, let layer = clip.layer else { return }
    let animation = CASpringAnimation(perceptualDuration: 0.3, bounce: 0)
    animation.keyPath = "bounds.origin.x"
    animation.fromValue = (layer.presentation() ?? layer).bounds.origin.x
    animation.toValue = CGFloat(page.rawValue) * clip.bounds.width
    layer.add(animation, forKey: "slide")
  }

  private func didScrollWheel(_ event: NSEvent, in view: NSView) -> NSEvent? {
    guard event.isInWindow(of: view) else { return event }
    switch WheelPaging(event) {
    case .step(let step):
      if let page = PanelPage(rawValue: shown.rawValue + step) {
        show(page)
      }
      return nil

    case .drop:
      return nil

    case .pass:
      return event
    }
  }
}

private struct PanelPageIndicator: View {
  let shown: PanelPage
  let onSelect: (PanelPage) -> Void

  var body: some View {
    HStack(spacing: 4) {
      ForEach(PanelPage.allCases, id: \.self) { page in
        let isShown = shown == page

        Button {
          onSelect(page)
        } label: {
          ZStack {
            Circle()
              .fill(Color.secondary)

            if isShown {
              Circle()
                .fill(Color.white)
                .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
          }
          .frame(width: 5, height: 5)
          .frame(width: 14, height: 14)
          .contentShape(.rect)
          .motionAnimation(.easeOut(duration: 0.2), value: isShown)
        }
        .buttonStyle(.panel)
        .accessibilityLabel(page.accessibilityLabel)
        .accessibilityAddTraits(isShown ? .isSelected : [])
      }
    }
    .padding(.horizontal, 4)
    .glassEffect(.regular, in: .capsule)
  }
}
