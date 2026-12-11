import AppKit
import SwiftUI
import Testing
import Usage

@testable import Panel
@testable import Providers
@testable import Quota

struct UsagePageTests {
  @Test @MainActor
  func `a hidden usage page reads only never read quota until shown`() async throws {
    let workspace = try UsageTestWorkspace()
    let failed = QuotaReading.unavailable(.sessionFailed)
    let preferences = ProviderPreferences(defaults: try scratch.makeIsolatedDefaults())
    let usage = UsageModel(pipeline: workspace.makePipeline(), now: { UsageFixture.timestamp })
    let sources = QuotaSources(
      codex: ScriptedQuotaSource([failed, failed]),
      claude: ScriptedQuotaSource([failed, failed]),
    )
    let quota = QuotaModel(sources: sources)

    func page(isShown: Bool) -> some View {
      UsagePage(maxHeight: 600, isShown: isShown)
        .environment(preferences)
        .environment(usage)
        .environment(quota)
    }

    preferences[isUsageEnabled: .codex] = false
    quota.refresh(preferences.quotaProviders)
    try await Poll.until { quota.statuses[.claude].latest != nil }
    let launchReading = quota.statuses[.claude]
    preferences[isUsageEnabled: .codex] = true

    let host = NSHostingView(rootView: page(isShown: false))
    host.layoutSubtreeIfNeeded()
    try await Poll.until { quota.statuses[.codex].latest != nil }
    #expect(quota.statuses[.claude] == launchReading)

    host.rootView = page(isShown: true)
    host.layoutSubtreeIfNeeded()
    try await Poll.until { quota.statuses[.claude] != launchReading && !quota.statuses[.claude].isBusy }
  }

  private let scratch = Scratch()
}
