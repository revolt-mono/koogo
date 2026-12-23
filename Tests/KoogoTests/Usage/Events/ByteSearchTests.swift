import Foundation
import Testing

@testable import Usage

struct ByteSearchTests {
  @Test(arguments: 0..<500 as Range<UInt64>)
  func `a marker is found exactly where a naive search finds one`(seed: UInt64) {
    var generator = SeededGenerator(seed: seed)
    // a tiny alphabet makes near misses common.
    let alphabet = Array("aab_".utf8)
    let line = Data((0..<Int.random(in: 0...40, using: &generator)).map { _ in
      alphabet[Int.random(in: alphabet.indices, using: &generator)]
    })

    for marker in ["b", "aab", "_ab", "ab_ab", "aa_"] as [StaticString] {
      let isFound = line.withUnsafeBytes { $0.contains(marker) }
      #expect(isFound == line.contains(Data("\(marker)".utf8)), "\(marker)")
    }
  }
}
