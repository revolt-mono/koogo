import AppKit
import ProcessKit

struct AppIdentity: Sendable {
  init(executablePath: String) {
    iconPath = AppBundle.path(containing: executablePath) ?? executablePath
    name = ((iconPath as NSString).lastPathComponent as NSString).deletingPathExtension
  }

  private init(name: String, iconPath: String) {
    self.name = name
    self.iconPath = iconPath
  }

  let name: String
  let iconPath: String

  /// launch services resolves registered bundles even when executables run from code-sign clones.
  static func running(_ pid: pid_t) -> AppIdentity? {
    guard
      let app = NSRunningApplication(processIdentifier: pid),
      let name = app.localizedName,
      let bundlePath = app.bundleURL?.path
    else { return nil }
    return AppIdentity(name: name, iconPath: bundlePath)
  }
}
