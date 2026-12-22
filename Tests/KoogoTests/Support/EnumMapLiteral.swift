import KoogoCore

extension EnumMap: ExpressibleByDictionaryLiteral {
  public init(dictionaryLiteral elements: (Key, Value)...) {
    let values = Dictionary(uniqueKeysWithValues: elements)
    precondition(values.count == Key.allCases.count, "a literal must cover every case")
    self.init { values[$0]! }
  }
}
