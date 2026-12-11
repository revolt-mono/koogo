import Foundation
import KoogoCore
import Observation

@MainActor
@Observable
package final class ProviderPreferences {
  package init(defaults: UserDefaults) {
    storage = PersistedValue(key: "provider-preferences", defaults: defaults)
    let loaded = storage.load()
    var seen = Set<Provider>()
    stored = Stored(
      order: ((loaded?.order ?? []) + Provider.allCases).filter { seen.insert($0).inserted },
      usageDisabled: loaded?.usageDisabled ?? [],
    )
  }

  package var order: [Provider] {
    stored.order
  }

  package var usageProviders: [Provider] {
    Provider.allCases.filter { self[isUsageEnabled: $0] }
  }

  package var quotaProviders: [QuotaProvider] {
    usageProviders.compactMap(\.quota)
  }

  subscript(isUsageEnabled provider: Provider) -> Bool {
    get { !stored.usageDisabled.contains(provider) }
    set {
      if newValue {
        stored.usageDisabled.remove(provider)
      } else {
        stored.usageDisabled.insert(provider)
      }
    }
  }

  func move(_ provider: Provider, to destination: Provider) {
    guard
      let source = order.firstIndex(of: provider),
      let target = order.firstIndex(of: destination),
      source != target
    else { return }
    var order = order
    order.remove(at: source)
    order.insert(provider, at: target)
    stored.order = order
  }

  private struct Stored: Codable {
    var order: [Provider]
    var usageDisabled: Set<Provider>
  }

  private let storage: PersistedValue<Stored>

  private var stored: Stored {
    didSet { storage.save(stored) }
  }
}
