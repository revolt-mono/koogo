import Foundation
import os

package struct PersistedValue<Value: Codable> {
  package init(key: String, defaults: UserDefaults) {
    self.key = key
    self.defaults = defaults
  }

  package func load() -> Value? {
    decode(Value.self)
  }

  package func loadDecodableElements<Element: Codable>() -> [Element]? where Value == [Element] {
    guard let elements = decode([Lossy<Element>].self) else {
      return nil
    }
    let decoded = elements.compactMap(\.value)
    let dropped = elements.count - decoded.count
    if dropped > 0 {
      Logger.app.warning("dropped \(dropped) undecodable elements of \(key, privacy: .public)")
    }
    return decoded
  }

  package func save(_ value: Value) {
    do {
      defaults.set(try PropertyListEncoder().encode(value), forKey: key)
    } catch {
      Logger.app.warning("dropped unencodable \(key, privacy: .public): \(error, privacy: .public)")
    }
  }

  private let key: String
  private let defaults: UserDefaults

  private func decode<Decoded: Decodable>(_: Decoded.Type) -> Decoded? {
    guard let data = defaults.data(forKey: key) else {
      return nil
    }
    do {
      return try PropertyListDecoder().decode(Decoded.self, from: data)
    } catch {
      Logger.app.warning("dropped undecodable \(key, privacy: .public): \(error, privacy: .public)")
      return nil
    }
  }
}

private struct Lossy<Element: Decodable>: Decodable {
  init(from decoder: any Decoder) {
    value = try? Element(from: decoder)
  }

  let value: Element?
}
