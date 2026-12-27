import Testing

@testable import Activity

struct BatteryStateTests {
  @Test
  func `a charging battery reads its charge estimate draw health and cycles`() throws {
    let battery = try #require(BatteryState.stub(draw: 14.3))

    #expect(battery.charge == 0.8)
    #expect(battery.supply == .charging(timeToFull: .seconds(80 * 60)))
    let draw = try #require(battery.draw)
    #expect(abs(draw - 14.3) < 0.0001)
    #expect(abs(battery.health - 0.98992) < 0.0001)
    #expect(battery.cycles == 212)
  }

  @Test
  func `supply follows the power source and all ones means no estimate`() throws {
    let cases: [(properties: [String: Any], supply: BatteryState.Supply)] = [
      (["IsCharging": false], .external),
      (["ExternalConnected": false, "TimeRemaining": 125], .discharging(timeToEmpty: .seconds(125 * 60))),
      (["ExternalConnected": false, "TimeRemaining": 65535], .discharging(timeToEmpty: nil)),
    ]
    for (properties, supply) in cases {
      #expect(try #require(BatteryState.stub(properties: properties)).supply == supply)
    }
  }

  @Test
  func `without telemetry the draw is the battery power only while discharging`() throws {
    var properties = BatteryState.stubProperties()
    properties["PowerTelemetryData"] = nil
    let external = try #require(BatteryState(properties: properties))
    properties["ExternalConnected"] = false
    let discharging = try #require(BatteryState(properties: properties))

    #expect(external.draw == nil)
    let draw = try #require(discharging.draw)
    #expect(abs(draw - 12) < 0.0001)
  }

  @Test
  func `a fresh cell caps health and macos 26 capacities sit at the top level`() throws {
    var properties = BatteryState.stubProperties()
    properties["BatteryData"] = ["CycleCount": 212]
    properties["AppleRawMaxCapacity"] = 6_311
    properties["DesignCapacity"] = 6_249
    let battery = try #require(BatteryState(properties: properties))

    #expect(battery.health == 1)
  }

  @Test
  func `an entry without capacities is no battery`() {
    #expect(BatteryState(properties: ["CurrentCapacity": 80, "MaxCapacity": 100]) == nil)
    #expect(BatteryState(properties: [:]) == nil)
  }
}
