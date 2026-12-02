import Observation

/// held by `QuickActionModels`; its row appearing starts a scan and disappearing cancels it. started actions finish after
/// the popover closes, and a failure stays until activated.
@MainActor
@Observable
final class QuickActionModel<Targets: Sendable> {
  convenience init(
    scan: @escaping @Sendable () async throws -> Targets?,
    perform action: @escaping @Sendable (Targets) async throws -> Void,
  ) {
    self.init(source: .scan(scan), perform: action)
  }

  private init(source: Source, perform action: @escaping @Sendable (Targets) async throws -> Void) {
    self.source = source
    self.action = action
    phase =
      switch source {
      case .fixed(let targets): .ready(targets)
      case .scan: .unscanned
      }
  }

  enum Phase {
    case unscanned
    case scanning(Task<Void, Never>)
    case empty
    case ready(Targets)
    case performing(Targets)
    case scanFailed(String)
    case performFailed(String)
  }

  private(set) var phase: Phase

  var activate: (@MainActor () -> Void)? {
    switch phase {
    case .ready: perform
    case .scanFailed,
         .performFailed: startScan
    case .unscanned,
         .scanning,
         .empty,
         .performing: nil
    }
  }

  func refresh() {
    switch phase {
    case .performing,
         .performFailed:
      break
    case .unscanned,
         .scanning,
         .empty,
         .ready,
         .scanFailed:
      startScan()
    }
  }

  func cancel() {
    guard case .scanning(let task) = phase else {
      return
    }
    task.cancel()
    phase = .unscanned
  }

  private enum Source {
    case fixed(Targets)
    case scan(@Sendable () async throws -> Targets?)
  }

  private let source: Source
  private let action: @Sendable (Targets) async throws -> Void

  private func perform() {
    guard case .ready(let targets) = phase else {
      return
    }
    phase = .performing(targets)
    Task {
      do {
        try await action(targets)
        startScan()
      } catch {
        phase = .performFailed(error.localizedDescription)
      }
    }
  }

  private func startScan() {
    cancel()
    switch source {
    case .fixed(let targets):
      phase = .ready(targets)
    case .scan(let scan):
      phase = .scanning(
        Task {
          let result = await Result { try await scan() }
          guard !Task.isCancelled else {
            return
          }
          phase =
            switch result {
            case .success(let targets): targets.map(Phase.ready) ?? .empty
            case .failure(let error): .scanFailed(error.localizedDescription)
            }
        }
      )
    }
  }
}

extension QuickActionModel where Targets == Void {
  convenience init(perform action: @escaping @Sendable () async throws -> Void) {
    self.init(source: .fixed(()), perform: { try await action() })
  }
}

extension QuickActionModel.Phase: Equatable where Targets: Equatable { }
