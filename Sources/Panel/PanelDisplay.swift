import AppKit
import PanelUI

struct PanelDisplay {
  @MainActor
  init?(_ screen: NSScreen?) {
    guard let screen, let id = screen.cgDirectDisplayID else { return nil }
    scale = Self.scale(points: screen.frame.size, millimeters: CGDisplayScreenSize(id))
    visibleHeight = screen.visibleFrame.height
  }

  let scale: CGFloat
  let visibleHeight: CGFloat

  /// matches the design's physical size without shrinking or filling more of the screen's height.
  static func scale(points: CGSize, millimeters: CGSize) -> CGFloat {
    let densityRatio = density(points, millimeters) / density(design.points, design.millimeters)
    let heightRatio = points.height / design.points.height
    // a fractional window width leaves a transparent sliver at the panel edge.
    return (PanelLayout.width * max(1, min(densityRatio, heightRatio))).rounded() / PanelLayout.width
  }

  /// a 27 inch 4k display at 2x.
  private static let design = (
    points: CGSize(width: 1_920, height: 1_080),
    millimeters: CGSize(width: 596, height: 335),
  )

  private static func density(_ points: CGSize, _ millimeters: CGSize) -> CGFloat {
    hypot(points.width, points.height) / hypot(millimeters.width, millimeters.height)
  }
}
