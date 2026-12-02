import CZstd
import System

enum LogFile {
  /// hands out each complete line of a plain or zstd log. false when the file could not be read to its end.
  static func forEachLine(at path: String, _ consume: (UnsafeRawBufferPointer) -> Void) -> Bool {
    guard let file = try? FileDescriptor.open(FilePath(path), .readOnly) else {
      return false
    }
    defer { try? file.close() }
    if path.hasSuffix(".zst") {
      return decompress(file, consume)
    }
    var lines = LineBuffer(byteCount: 1 << 18)
    while true {
      guard let count = try? file.read(into: lines.spaceToFill()) else {
        return false
      }
      guard count > 0 else {
        return true
      }
      lines.handOutLines(filled: count, consume: consume)
    }
  }

  /// a corrupt archive keeps the lines decoded before the damage; rereading an unchanged file cannot recover more.
  private static func decompress(_ file: FileDescriptor, _ consume: (UnsafeRawBufferPointer) -> Void) -> Bool {
    guard let stream = ZSTD_createDStream() else {
      return false
    }
    defer { ZSTD_freeDStream(stream) }
    let compressed = UnsafeMutableRawBufferPointer.allocate(byteCount: ZSTD_DStreamInSize(), alignment: 1)
    defer { compressed.deallocate() }
    var lines = LineBuffer(byteCount: ZSTD_DStreamOutSize())
    while true {
      guard let count = try? file.read(into: compressed) else {
        return false
      }
      guard count > 0 else {
        return true
      }
      var input = ZSTD_inBuffer(src: compressed.baseAddress, size: count, pos: 0)
      // a full output buffer holds back decoded bytes even after the input is consumed.
      var isOutputFilled = true
      while input.pos < input.size || isOutputFilled {
        let space = lines.spaceToFill()
        var output = ZSTD_outBuffer(dst: space.baseAddress, size: space.count, pos: 0)
        guard ZSTD_isError(ZSTD_decompressStream(stream, &output, &input)) == 0 else {
          return true
        }
        isOutputFilled = output.pos == output.size
        lines.handOutLines(filled: output.pos, consume: consume)
      }
    }
  }
}
