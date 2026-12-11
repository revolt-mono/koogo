import Observation
import Sparkle

@MainActor
@Observable
package final class UpdateModel: NSObject {
  package override init() {
    super.init()
  }

  package private(set) var isUpdateAvailable = false

  package func start() {
    updaterController.startUpdater()
  }

  func checkForUpdates() {
    updaterController.updater.checkForUpdates()
  }

  @ObservationIgnored private lazy var updaterController = SPUStandardUpdaterController(
    startingUpdater: false,
    updaterDelegate: nil,
    userDriverDelegate: self,
  )
}

extension UpdateModel: @MainActor SPUStandardUserDriverDelegate {
  package var supportsGentleScheduledUpdateReminders: Bool {
    true
  }

  package func standardUserDriverShouldHandleShowingScheduledUpdate(
    _: SUAppcastItem,
    andInImmediateFocus _: Bool,
  ) -> Bool {
    false
  }

  package func standardUserDriverWillHandleShowingUpdate(
    _ handleShowingUpdate: Bool,
    forUpdate _: SUAppcastItem,
    state _: SPUUserUpdateState,
  ) {
    if !handleShowingUpdate {
      isUpdateAvailable = true
    }
  }

  package func standardUserDriverDidReceiveUserAttention(forUpdate _: SUAppcastItem) {
    isUpdateAvailable = false
  }

  package func standardUserDriverWillFinishUpdateSession() {
    isUpdateAvailable = false
  }
}
