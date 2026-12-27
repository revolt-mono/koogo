struct LaunchServicesRole {
  enum Kind: String {
    case foreground = "Foreground"
    case menuBar = "UIElement"
    case background = "BackgroundOnly"
  }

  let kind: Kind?
  let bundlePath: String?

  /// launch services also gives xpc services and plain executables the menu bar type.
  func owns(_ other: LaunchServicesRole) -> Bool {
    switch other.kind {
    case .foreground:
      return false

    case .menuBar:
      guard let otherPath = other.bundlePath, otherPath.hasSuffix(".app") else { return true }
      return bundlePath.map { otherPath.hasPrefix("\($0)/") } ?? false

    case .background,
         nil:
      return true
    }
  }
}
