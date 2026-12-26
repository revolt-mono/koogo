import Foundation
import KoogoCore
import os

struct PiModelCatalog: Sendable {
  init(home: URL) {
    var names = [ModelID: String]()
    let stored = Self.decode([String: ProviderModels].self, at: home.appending(path: "models-store.json")) ?? [:]
    let custom = Self.decode(CustomModels.self, at: home.appending(path: "models.json"))?.providers ?? [:]
    for (provider, configuration) in [stored, custom].joined() {
      for model in configuration.models ?? [] {
        names[.routed(provider: provider, model: model.id)] = model.name ?? model.id
      }
      for (model, override) in configuration.modelOverrides ?? [:] {
        if let name = override.name {
          names[.routed(provider: provider, model: model)] = name
        }
      }
    }
    self.names = names
  }

  func name(of model: ModelID) -> String? {
    names[model]
  }

  private struct Model: Decodable {
    let id: String
    let name: String?
  }

  private struct ModelOverride: Decodable {
    let name: String?
  }

  private struct ProviderModels: Decodable {
    let models: [Model]?
    let modelOverrides: [String: ModelOverride]?
  }

  private struct CustomModels: Decodable {
    let providers: [String: ProviderModels]
  }

  private let names: [ModelID: String]

  private static func decode<Value: Decodable>(_ type: Value.Type, at url: URL) -> Value? {
    guard let data = try? Data(contentsOf: url) else {
      return nil
    }
    let decoder = JSONDecoder()
    decoder.allowsJSON5 = true
    do {
      return try decoder.decode(type, from: data)
    } catch {
      Logger.usage.warning("dropped undecodable pi \(type, privacy: .public): \(error, privacy: .public)")
      return nil
    }
  }
}
