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

  mutating func handOutLines(filled count: Int, consume: (UnsafeRawBufferPointer) -> Void) {
    let base = bytes.baseAddress!
    var unscanned = filledCount
    filledCount += count
    while let newline = memchr(base + unscanned, 0x0A, filledCount - unscanned) {
      let lineEnd = base.distance(to: newline)
      consume(UnsafeRawBufferPointer(start: base + partialLineStart, count: lineEnd - partialLineStart))
      partialLineStart = lineEnd + 1
      unscanned = partialLineStart
    }
  }

  private var bytes: UnsafeMutableRawBufferPointer
  private var partialLineStart = 0
  private var filledCount = 0
}
