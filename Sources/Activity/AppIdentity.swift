import AppKit

struct AppIdentity: Sendable {
  init(executablePath: String) {
    let components = (executablePath as NSString).pathComponents
    iconPath =
      components.lastIndex { $0.hasSuffix(".app") }
        .map { NSString.path(withComponents: Array(components[...$0])) } ?? executablePath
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
