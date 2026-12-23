import SwiftUI

package enum PanelLayout {
  package static let width: CGFloat = 320
  package static let inset: CGFloat = 12
  package static let cardInset: CGFloat = 12
  package static let popoverInset: CGFloat = 16
  package static let popoverWidth: CGFloat = 296
  package static let columnGap: CGFloat = 14
  package static let gap: CGFloat = 12
  package static let sectionGap: CGFloat = 14
  package static let pageScrollMargins = EdgeInsets(top: gap, leading: inset, bottom: pageIndicatorInset, trailing: inset)

  private static let pageIndicatorInset: CGFloat = 28
}
