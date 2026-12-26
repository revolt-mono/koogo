import KoogoCore

extension EnumMap: ExpressibleByDictionaryLiteral {
  public init(dictionaryLiteral elements: (Key, Value)...) {
    let values = Dictionary(uniqueKeysWithValues: elements)
    self.init { values[$0]! }
  }
}
