import CZstd
import System

enum LogFile {
  /// thrown after handing out every line decoded before the damage.
  struct DamagedArchive: Error { }

  static func forEachLine(at path: String, _ consume: (UnsafeRawBufferPointer) -> Void) throws {
    let file = try FileDescriptor.open(FilePath(path), .readOnly)
    try file.closeAfter {
      if path.hasSuffix(".zst") {
        try decompress(file, consume)
      } else {
        var lines = LineBuffer(byteCount: 1 << 18)
        while case let count = try file.read(into: lines.spaceToFill()), count > 0 {
          lines.handOutLines(filled: count, consume: consume)
        }
      }
    }
  }

  private static func decompress(_ file: FileDescriptor, _ consume: (UnsafeRawBufferPointer) -> Void) throws {
    guard let stream = ZSTD_createDStream() else {
      throw Errno.noMemory
    }
    defer { ZSTD_freeDStream(stream) }
    let compressed = UnsafeMutableRawBufferPointer.allocate(byteCount: ZSTD_DStreamInSize(), alignment: 1)
    defer { compressed.deallocate() }
    var lines = LineBuffer(byteCount: ZSTD_DStreamOutSize())
    while case let count = try file.read(into: compressed), count > 0 {
      var input = ZSTD_inBuffer(src: compressed.baseAddress, size: count, pos: 0)
      // a full output buffer holds back decoded bytes even after the input is consumed.
      var isOutputFilled = true
      while input.pos < input.size || isOutputFilled {
        let space = lines.spaceToFill()
        var output = ZSTD_outBuffer(dst: space.baseAddress, size: space.count, pos: 0)
        guard ZSTD_isError(ZSTD_decompressStream(stream, &output, &input)) == 0 else {
          throw DamagedArchive()
        }
        isOutputFilled = output.pos == output.size
        lines.handOutLines(filled: output.pos, consume: consume)
      }
    }
  }
}
