import Foundation
import Testing

@testable import Koogo

@MainActor
struct ProviderPreferencesTests {
  @Test
  func `defaults show every provider and fetch every quota in declaration order`() throws {
    let preferences = ProviderPreferences(defaults: try scratch.makeIsolatedDefaults())

    #expect(preferences.usageProviders == Provider.allCases)
    #expect(preferences.quotaProviders == [.codex, .claude])
  }

  @Test
  func `moved provider takes the target slot and orders quota providers too`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let preferences = ProviderPreferences(defaults: defaults)

    preferences.move(.piAgent, to: .codex)
    #expect(preferences.order == [.piAgent, .codex, .claude])
    preferences.move(.claude, to: .codex)
    #expect(preferences.order == [.piAgent, .claude, .codex])
    preferences.move(.piAgent, to: .piAgent)
    #expect(preferences.quotaProviders == [.claude, .codex])

    #expect(ProviderPreferences(defaults: defaults).order == [.piAgent, .claude, .codex])
  }

  @Test
  func `hiding a provider persists and drops its quota`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let preferences = ProviderPreferences(defaults: defaults)

    preferences[isUsageEnabled: .codex] = false

    #expect(preferences.usageProviders == [.claude, .piAgent])
    #expect(preferences.quotaProviders == [.claude], "a provider hidden from usage fetches no quota")

    let relaunched = ProviderPreferences(defaults: defaults)
    #expect(relaunched.usageProviders == [.claude, .piAgent])
    relaunched[isUsageEnabled: .codex] = true
    #expect(ProviderPreferences(defaults: defaults).usageProviders == Provider.allCases)
  }

  @Test
  func `undecodable storage falls back to defaults`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    ProviderPreferences(defaults: defaults)[isUsageEnabled: .codex] = false
    defaults.set(Data("junk".utf8), forKey: "provider-preferences")

    let preferences = ProviderPreferences(defaults: defaults)

    #expect(preferences.order == Provider.allCases)
    #expect(preferences.usageProviders == Provider.allCases)
  }

  @Test
  func `repeated stored providers keep their first slot`() throws {
    let defaults = try scratch.makeIsolatedDefaults()
    let stored: [String: Any] = ["order": ["piAgent", "codex", "piAgent"], "usageDisabled": [String]()]
    defaults.set(
      try PropertyListSerialization.data(fromPropertyList: stored, format: .binary, options: 0),
      forKey: "provider-preferences",
    )

    let preferences = ProviderPreferences(defaults: defaults)

    #expect(preferences.order == [.piAgent, .codex, .claude])
    #expect(preferences.quotaProviders == [.codex, .claude])
  }

  private let scratch = Scratch()
}
