import Foundation
import Testing

@testable import Usage

struct JSONObjectTests {
  @Test(arguments: 0..<500 as Range<UInt64>)
  func `members read back in any order`(seed: UInt64) throws {
    var generator = SeededGenerator(seed: seed)
    let sample = SampleObject(depth: 3, using: &generator)

    try withObject(try sample.json(using: &generator)) { object in
      try sample.expectMembers(in: &object, using: &generator)
      try object.expectComplete()
    }
  }

  @Test(arguments: 0..<2_000 as Range<UInt64>)
  func `edited json is complete only when foundation accepts the text`(seed: UInt64) throws {
    var generator = SeededGenerator(seed: seed)
    let json = try SampleObject(depth: 2, using: &generator).json(using: &generator)
    var characters = json.filter { $0 != "\\" }.map(\.self)
    let start = Int.random(in: characters.indices, using: &generator)
    let end = Int.random(in: start...min(start + 2, characters.count), using: &generator)
    let inserted = #"{}[]:," 01.-tn"#.shuffled(using: &generator).prefix(.random(in: 0...2, using: &generator))
    characters.replaceSubrange(start..<end, with: inserted)
    let text = String(characters)

    let isJSON = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) is [String: Any]
    let isComplete = (try? withObject(text) { object in
      let absent = try object.string("absent")
      try object.expectComplete()
      return absent == nil
    }) ?? false

    #expect(isComplete == isJSON, "\(text)")
  }

  @Test
  func `counts outside the unsigned range are malformed`() throws {
    try #expect(withObject(#"{"count":18446744073709551615}"#) { try $0.unsigned("count") } == .max)
    for number in ["18446744073709551616", "-1", "1.5", "\"1\"", "true", "{}"] {
      #expect(throws: MalformedUsageRecord.self, "\(number)") {
        try withObject(#"{"count":\#(number)}"#) { try $0.unsigned("count") }
      }
    }
  }

  private func withObject<Value>(_ text: String, _ body: (inout JSONObject) throws -> Value) throws -> Value {
    try Data(text.utf8).withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
      var object = try JSONObject(bytes)
      return try body(&object)
    }
  }
}

private struct SampleObject {
  init(depth: Int, using generator: inout SeededGenerator) {
    members = Self.names.shuffled(using: &generator).prefix(.random(in: 0...Self.names.count, using: &generator)).map {
      (name: $0, value: Value(depth: depth, using: &generator))
    }
  }

  func json(using generator: inout SeededGenerator) throws -> String {
    func gap() -> String {
      String(repeating: " ", count: .random(in: 0...1, using: &generator))
    }
    var text = "{" + gap()
    for (index, member) in members.enumerated() {
      text += index == 0 ? "" : "," + gap()
      text += "\"\(member.name)\"" + gap() + ":" + gap()
      text += try member.value.json(using: &generator) + gap()
    }
    return text + "}"
  }

  func expectMembers(in object: inout JSONObject, using generator: inout SeededGenerator) throws {
    for name in (Self.names + Self.names).shuffled(using: &generator) {
      switch members.first(where: { "\($0.name)" == "\(name)" })?.value {
      case .text(let text):
        try #expect(object.string(name) == text)

      case .count(let count):
        try #expect(object.unsigned(name) == count)

      case .object(let expected):
        var nested = try #require(try object.object(name))
        try expected.expectMembers(in: &nested, using: &generator)

      case .null,
           nil:
        try #expect(object.string(name) == nil)

      case .unread:
        break
      }
    }
  }

  private enum Value {
    case text(String)
    case count(UInt64)
    case object(SampleObject)
    case null
    case unread

    init(depth: Int, using generator: inout SeededGenerator) {
      self =
        switch Int.random(in: 0..<(depth > 0 ? 6 : 4), using: &generator) {
        case 0:
          .text(Self.text(using: &generator))
        case 1:
          .count(.random(in: 0...(.max), using: &generator))
        case 2:
          .null
        case 3:
          .unread
        default:
          .object(SampleObject(depth: depth - 1, using: &generator))
        }
    }

    func json(using generator: inout SeededGenerator) throws -> String {
      switch self {
      case .text(let text):
        String(decoding: try JSONEncoder().encode(text), as: UTF8.self)
      case .count(let count):
        "\(count)"
      case .object(let object):
        try object.json(using: &generator)
      case .null:
        "null"
      case .unread:
        #"["]",{"a":"}"},[],[true, -1.5e-7]]"#
      }
    }

    private static func text(using generator: inout SeededGenerator) -> String {
      let alphabet = Array("ab\"\\/{}[]:,é鳥 \u{1}\n")
      return String((0..<Int.random(in: 0...12, using: &generator)).map { _ in
        alphabet[Int.random(in: alphabet.indices, using: &generator)]
      })
    }
  }

  private static let names: [StaticString] = ["a", "b", "ab", "type", "types", "usage"]

  private let members: [(name: StaticString, value: Value)]
}
