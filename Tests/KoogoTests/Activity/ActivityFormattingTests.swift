import Testing

@testable import Activity

struct ActivityFormattingTests {
  @Test
  func `bytes switch units at a gigabyte`() {
    #expect(Measure.bytes(22_752_738_181) == "21.19 GB")
    #expect(Measure.bytes(1 << 30) == "1.00 GB")
    #expect(Measure.bytes(1 << 30 - 1) == "1.00 GB")
    #expect(Measure.bytes(1_023 << 20) == "1,023 MB")
    #expect(Measure.bytes(956_301_312) == "912 MB")
    #expect(Measure.bytes(0) == "0 MB")
  }

  @Test
  func `percent rounds to whole numbers`() {
    #expect(Measure.percent(0.314) == "31%")
    #expect(Measure.percent(0.005) == "1%")
    #expect(Measure.percent(1) == "100%")
  }

  @Test
  func `battery estimates keep whole hours and minutes`() {
    let supply = BatteryState.Supply.charging(timeToFull: .seconds(25 * 3_600 + 45 * 60 + 59))
    #expect(supply.value == "25h 45m")
  }

  @Test
  func `watts keep one decimal`() {
    #expect(Measure.watts(14.26) == "14.3 W")
    #expect(Measure.watts(0) == "0.0 W")
  }
}
