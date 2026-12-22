import Foundation
import KoogoCore
import os

struct PiModelCatalog: Sendable {
  init(home: URL?) {
    guard let home else {
      names = [:]
      return
    }
    var names = [ModelID: String]()
    let stored = Self.decode([String: StoredProvider].self, at: home.appending(path: "models-store.json")) ?? [:]
    for (provider, configuration) in stored {
      for model in configuration.models {
        names[Self.modelID(provider: provider, model: model.id)] = model.name
      }
    }
    let custom = Self.decode(CustomModels.self, at: home.appending(path: "models.json"), allowsJSON5: true)
    for (provider, configuration) in custom?.providers ?? [:] {
      for model in configuration.models ?? [] {
        names[Self.modelID(provider: provider, model: model.id)] = model.name ?? model.id
      }
      for (model, override) in configuration.modelOverrides ?? [:] {
        if let name = override.name {
          names[Self.modelID(provider: provider, model: model)] = name
        }
      }
    }
    self.names = names
  }

  static func modelID(provider: String, model: String) -> ModelID {
    ModelID(rawValue: "\(provider)/\(model)")
  }

  func name(of model: ModelID) -> String? {
    names[model] ?? model.rawValue.split(separator: "/", maxSplits: 1).last.map(String.init)
  }

  private struct StoredModel: Decodable {
    let id: String
    let name: String
  }

  private struct CustomModel: Decodable {
    let id: String
    let name: String?
  }

  private struct ModelOverride: Decodable {
    let name: String?
  }

  private struct StoredProvider: Decodable {
    let models: [StoredModel]
  }

  private struct CustomProvider: Decodable {
    let models: [CustomModel]?
    let modelOverrides: [String: ModelOverride]?
  }

  private struct CustomModels: Decodable {
    let providers: [String: CustomProvider]
  }

  private let names: [ModelID: String]

  private static func decode<Value: Decodable>(
    _ type: Value.Type,
    at url: URL,
    allowsJSON5: Bool = false,
  ) -> Value? {
    guard let data = try? Data(contentsOf: url) else {
      return nil
    }
    let decoder = JSONDecoder()
    decoder.allowsJSON5 = allowsJSON5
    do {
      return try decoder.decode(type, from: data)
    } catch {
      Logger.usage.warning("dropped undecodable pi \(type, privacy: .public): \(error, privacy: .public)")
      return nil
    }
  }
}
