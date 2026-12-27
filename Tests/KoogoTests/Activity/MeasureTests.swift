import Testing

@testable import Activity

struct MeasureTests {
  @Test
  func `bytes switch units at a gigabyte`() {
    #expect(Measure.bytes(22_752_738_181) == "21.19 GB")
    #expect(Measure.bytes(1 << 30) == "1.00 GB")
    #expect(Measure.bytes(1 << 30 - 1) == "1.00 GB")
    #expect(Measure.bytes(1_023 << 20) == "1,023 MB")
    #expect(Measure.bytes(0) == "0 MB")
  }
}
