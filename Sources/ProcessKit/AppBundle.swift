import Foundation

package enum AppBundle {
  package static func path(containing executablePath: String) -> String? {
    let components = (executablePath as NSString).pathComponents
    return components.lastIndex { $0.hasSuffix(".app") }
      .map { NSString.path(withComponents: Array(components[...$0])) }
  }
}
