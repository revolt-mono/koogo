import Foundation
import Testing

@testable import Usage

struct LineBufferTests {
  @Test(arguments: 0..<200 as Range<UInt64>)
  func `chunks of any size yield the same lines as splitting the whole input`(seed: UInt64) {
    var generator = SeededGenerator(seed: seed)
    let input = (0..<Int.random(in: 0...400, using: &generator)).map { _ in
      Int.random(in: 0..<12, using: &generator) == 0 ? 0x0A : UInt8.random(in: 0x61...0x7A, using: &generator)
    }

    var lines = [[UInt8]]()
    var buffer = LineBuffer(byteCount: .random(in: 1...16, using: &generator))
    var remaining = input[...]
    while !remaining.isEmpty {
      let space = buffer.spaceToFill()
      let chunk = remaining.prefix(.random(in: 1...space.count, using: &generator))
      space.copyBytes(from: chunk)
      buffer.handOutLines(filled: chunk.count) { lines.append(Array($0)) }
      remaining = remaining.dropFirst(chunk.count)
    }

    // the text after the last newline may still be growing.
    #expect(lines == input.split(separator: 0x0A, omittingEmptySubsequences: false).dropLast().map(Array.init))
  }
}
