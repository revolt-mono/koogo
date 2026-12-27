import Foundation
import ProcessKit

struct LingeringApp: Sendable {
  let name: String
  let remnantNames: [String]

  fileprivate static func load(_ app: LaunchServicesApp) async throws -> LingeringApp? {
    let remnants = try await AppRemnants.load(of: app)
    guard let name = app.name, !remnants.isEmpty else { return nil }
    let processNames = remnants.pids.compactMap(LibProc.executablePath).map { ($0 as NSString).lastPathComponent }
    return LingeringApp(
      name: name,
      remnantNames: Set(processNames).sorted() + remnants.jobs.map(\.label),
      app: app,
    )
  }

  fileprivate func forceTerminate() async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    var remnants = try await AppRemnants.load(of: app)
    while !remnants.isEmpty {
      guard ContinuousClock.now < deadline else { throw LingeringApps.Failure.termination(self) }
      try await remnants.forceTerminate()
      try await Task.sleep(for: .milliseconds(20))
      remnants = try await AppRemnants.load(of: app, removedJobCoalitions: remnants.jobCoalitions)
    }
  }

  private let app: LaunchServicesApp
}

struct LingeringApps: Sendable {
  init?(_ apps: [LingeringApp]) {
    guard !apps.isEmpty else {
      return nil
    }
    values = apps
  }

  enum Failure: LocalizedError {
    case scan
    case termination(LingeringApp)

    var errorDescription: String? {
      switch self {
      case .scan:
        "Could not read lingering apps."
      case .termination(let app):
        "Could not stop \(app.name)."
      }
    }
  }

  let values: [LingeringApp]

  @concurrent
  static func running() async throws -> LingeringApps? {
    var apps = [LingeringApp]()
    for app in try LaunchServicesApp.lingering() {
      if let app = try await LingeringApp.load(app) {
        apps.append(app)
      }
    }
    return LingeringApps(apps)
  }

  @concurrent
  func forceTerminate() async throws {
    var firstFailure: any Error?
    for app in values {
      do {
        try await app.forceTerminate()
      } catch {
        firstFailure = firstFailure ?? error
      }
    }
    if let firstFailure {
      throw firstFailure
    }
  }
}
