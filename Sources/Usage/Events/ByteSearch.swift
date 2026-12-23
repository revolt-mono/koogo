import Darwin

extension UnsafeRawBufferPointer {
  /// `memchr` is vectorized on macos, unlike `memmem`, and stays fast in debug builds, unlike swift simd.
  func contains(_ marker: StaticString) -> Bool {
    let text = UnsafeBufferPointer(start: marker.utf8Start, count: marker.utf8CodeUnitCount)
    guard let base = baseAddress, count >= text.count else {
      return false
    }
    // quotes and lowercase letters fill json, so any other byte in the marker leaves fewer places to compare.
    let anchor = text.firstIndex { $0 != UInt8(ascii: "\"") && !(UInt8(ascii: "a")...UInt8(ascii: "z")).contains($0) } ?? 0
    let anchorByte = Int32(text[anchor])
    let end = base + count - (text.count - anchor - 1)
    var position = base + anchor
    while let hit = memchr(position, anchorByte, end - position) {
      if memcmp(hit - anchor, marker.utf8Start, text.count) == 0 {
        return true
      }
      position = UnsafeRawPointer(hit) + 1
    }
    return false
  }
}
