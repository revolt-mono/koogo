import Foundation
import Testing

@testable import QuickActions

struct LingeringAppsTests {
  @Test
  func `lingering app needs a process to stop and spares the app koogo runs under`() {
    #expect(LingeringApp.stub("Notes", processes: []) == nil)
    #expect(LingeringApp.stub("Terminal", processes: [(7, "zsh"), (ProcessInfo.processInfo.processIdentifier, "Koogo")]) == nil)
  }
}
