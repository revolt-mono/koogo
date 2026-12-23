import Darwin

extension UnsafeRawBufferPointer {
  func contains(_ marker: StaticString) -> Bool {
    let text = UnsafeBufferPointer(start: marker.utf8Start, count: marker.utf8CodeUnitCount)
    guard let base = baseAddress, count >= text.count else {
      return false
    }
    // quotes and lowercase letters are common in json.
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
