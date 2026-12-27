import Foundation
import ProcessKit

/// launch services keeps an exited app listed, as the dock does, until everything the app started is gone.
struct LaunchServicesApp: Sendable {
  var name: String? {
    item("LSDisplayName") as? String
  }

  var pid: pid_t? {
    item("pid") as? pid_t
  }

  var isLingering: Bool {
    item(Self.lingeringKey) as? Bool == true
  }

  /// includes the coalitions of earlier runs, where the processes of those runs stay.
  var coalitions: Set<UInt64> {
    let current = withHelpers.compactMap { $0.item("LSApplicationCoalitionIDKey") as? UInt64 }
    let earlier = withHelpers.flatMap { $0.item("LSApplicationRelatedCoalitionsIDsArrayKey") as? [UInt64] ?? [] }
    return Set(current + earlier)
  }

  var loadedJobLabels: [String] {
    withHelpers.flatMap { $0.item("LSApplicationLoadedJobsArrayKey") as? [String] ?? [] }
  }

  /// launch services counts every menu bar app an exited app opened as left behind.
  var openedIndependentMenuBarApp: Bool {
    opened.contains { $0.kind == .menuBar && !owns($0) }
  }

  static func running() throws -> [LaunchServicesApp] {
    try matching([:])
  }

  static func lingering() throws -> [LaunchServicesApp] {
    try matching([
      "LSApplicationCopyMatchingApplicationsIncludeExitedApplicationsKey": true,
      lingeringKey: true,
    ])
    .filter { $0.kind != .background }
  }

  /// launch services also gives xpc services and plain executables the menu bar type.
  func owns(_ other: LaunchServicesApp) -> Bool {
    switch other.kind {
    case .foreground:
      return false

    case .menuBar:
      guard let bundlePath, let otherPath = other.bundlePath else { return true }
      return !otherPath.hasSuffix(".app") || otherPath.hasPrefix("\(bundlePath)/")

    case .background,
         nil:
      return true
    }
  }

  private enum Kind: String {
    case foreground = "Foreground"
    case menuBar = "UIElement"
    case background = "BackgroundOnly"
  }

  private typealias CopyMatchingApplications = @convention(c) (Int32, CFDictionary) -> Unmanaged<CFArray>?
  private typealias CopyApplicationInformationItem =
    @convention(c) (Int32, CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?

  private static let copyMatchingApplications = PrivateSymbol.function(
    named: "_LSCopyMatchingApplications",
    as: CopyMatchingApplications.self,
  )
  private static let copyApplicationInformationItem = PrivateSymbol.function(
    named: "_LSCopyApplicationInformationItem",
    as: CopyApplicationInformationItem.self,
  )
  private static let currentSession: Int32 = -2
  private static let lingeringKey =
    "LSApplicationExitedButHasRemainingCoalitionPIDsOrNonForegroundChildrenApplicationsKey"

  /// an immutable cf object.
  private nonisolated(unsafe) let serialNumber: CFTypeRef

  private var kind: Kind? {
    (item("ApplicationType") as? String).flatMap(Kind.init)
  }

  private var bundlePath: String? {
    item("LSBundlePath") as? String
  }

  private var opened: [LaunchServicesApp] {
    let serialNumbers = item("LSApplicationChildApplicationASNsArrayKey") as? [CFTypeRef] ?? []
    return serialNumbers.map(LaunchServicesApp.init)
  }

  private var withHelpers: [LaunchServicesApp] {
    [self] + opened.filter(owns)
  }

  private static func matching(_ query: [String: Any]) throws -> [LaunchServicesApp] {
    guard let copyMatchingApplications, copyApplicationInformationItem != nil else { throw LingeringApps.Failure.scan }
    let serialNumbers =
      copyMatchingApplications(currentSession, query as CFDictionary)?.takeRetainedValue() as? [CFTypeRef] ?? []
    return serialNumbers.map(LaunchServicesApp.init)
  }

  private func item(_ key: String) -> CFTypeRef? {
    Self.copyApplicationInformationItem?(Self.currentSession, serialNumber, key as CFString)?.takeRetainedValue()
  }
}
