import Darwin

struct LineBuffer: ~Copyable {
  init(byteCount: Int) {
    bytes = .allocate(byteCount: byteCount, alignment: 1)
  }

  deinit {
    bytes.deallocate()
  }

  mutating func spaceToFill() -> UnsafeMutableRawBufferPointer {
    if partialLineStart > 0 {
      memmove(bytes.baseAddress, bytes.baseAddress! + partialLineStart, filledCount - partialLineStart)
      filledCount -= partialLineStart
      partialLineStart = 0
    }
    if filledCount == bytes.count {
      let larger = UnsafeMutableRawBufferPointer.allocate(byteCount: bytes.count * 2, alignment: 1)
      larger.copyMemory(from: UnsafeRawBufferPointer(bytes))
      bytes.deallocate()
      bytes = larger
    }
    return UnsafeMutableRawBufferPointer(rebasing: bytes[filledCount...])
  }

  /// the returned bytes stay valid until the next `spaceToFill()`.
  @discardableResult
  mutating func handOutLines(filled count: Int, consume: (UnsafeRawBufferPointer) -> Void) -> UnsafeRawBufferPointer {
    let base = bytes.baseAddress!
    var lineStart = partialLineStart
    var unscanned = filledCount
    filledCount += count
    while let newline = memchr(base + unscanned, 0x0A, filledCount - unscanned) {
      let lineEnd = base.distance(to: newline)
      consume(UnsafeRawBufferPointer(start: base + lineStart, count: lineEnd - lineStart))
      lineStart = lineEnd + 1
      unscanned = lineStart
    }
    let handedOut = UnsafeRawBufferPointer(start: base + partialLineStart, count: lineStart - partialLineStart)
    partialLineStart = lineStart
    return handedOut
  }

  private var bytes: UnsafeMutableRawBufferPointer
  private var partialLineStart = 0
  private var filledCount = 0
}
