package struct EnumMap<Key: CaseIterable & Hashable, Value> where Key.AllCases == [Key] {
  package init(_ make: (Key) -> Value) {
    values = Key.allCases.map(make)
  }

  package private(set) var values: [Value]

  package var entries: some Sequence<(key: Key, value: Value)> {
    zip(Key.allCases, values).lazy.map { (key: $0, value: $1) }
  }

  package subscript(key: Key) -> Value {
    get { values[Self.slot(of: key)] }
    _modify { yield &values[Self.slot(of: key)] }
  }

  private static func slot(of key: Key) -> Int {
    Key.allCases.firstIndex(of: key)!
  }
}

extension EnumMap: Sendable where Key: Sendable, Value: Sendable { }

extension EnumMap: Equatable where Value: Equatable { }

extension EnumMap: Encodable where Key: Encodable & CodingKeyRepresentable, Value: Encodable {
  package func encode(to encoder: any Encoder) throws {
    try Dictionary(uniqueKeysWithValues: zip(Key.allCases, values)).encode(to: encoder)
  }
}
