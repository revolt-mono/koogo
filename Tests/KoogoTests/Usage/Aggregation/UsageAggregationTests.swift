import Foundation
import KoogoCore
import Testing

@testable import Usage

struct UsageAggregationTests {
  @Test
  func `snapshot preserves subcent provider costs`() {
    let snapshot = makeSnapshot(
      records: [
        .codex: [.stub(processedTokens: 1_000, costUSD: 0.005), .stub(processedTokens: 1_000, costUSD: 0.004)],
        .claude: [.stub(processedTokens: 1_000, costUSD: 0.005)],
      ]
    )
    #expect(snapshot.providers[.codex]?.periods[.today].total.cost.usd == Decimal(string: "0.009"))
    #expect(snapshot.providers[.codex]?.periods[.last30Days].total.cost.usd == Decimal(string: "0.009"))
    #expect(snapshot.providers[.claude]?.periods[.today].total.cost.usd == Decimal(string: "0.005"))
    #expect(snapshot.summary.today.current.cost.usd == Decimal(string: "0.014"))
  }

  @Test
  func `totals saturate instead of overflowing`() {
    let record = UsageRecord(
      timestamp: UsageFixture.timestamp,
      processedTokens: .max,
      cost: Picodollars(.max),
      model: nil,
    )
    let snapshot = makeSnapshot(records: [.piAgent: [record, record]])
    #expect(snapshot.summary.last7Days.current.processedTokens == .max)
    #expect(snapshot.summary.last7Days.current.cost == Picodollars(.max))
  }

  @Test
  func `cost change uses stock style zero baseline`() {
    for (current, previous, expected) in [
      (UInt64(5), UInt64(0), UsageCostChange.increase(fraction: 1)),
      (0, 5, .decrease(fraction: 1)),
      (0, 0, .unchanged),
      (15, 10, .increase(fraction: Decimal(1) / 2)),
      (5, 10, .decrease(fraction: Decimal(1) / 2)),
    ] {
      let change = UsageCostChange(current: Picodollars(current), previous: Picodollars(previous))
      #expect(change == expected)
    }
  }

  @Test
  func `previous 7 days end where the current 7 days start`() throws {
    let now = try Date("2026-03-31T12:00:00Z", strategy: .iso8601)
    let rows: [(String, Decimal)] = [
      ("2026-03-17T23:59:59Z", 1),
      ("2026-03-18T00:00:00Z", 0.005),
      ("2026-03-24T23:59:59Z", 0.005),
      ("2026-03-25T00:00:00Z", 0.05),
    ]

    let records = try rows.map { date, cost in
      UsageRecord.stub(processedTokens: 1_000, costUSD: cost, at: try Date(date, strategy: .iso8601))
    }
    let snapshot = makeSnapshot(
      records: [.codex: records],
      intervals: UsagePeriodIntervals(containing: now, calendar: UsageFixture.calendar),
    )

    #expect(snapshot.summary.last7Days.current.cost.usd == Decimal(string: "0.05"))
    #expect(snapshot.summary.last7Days.costChange == .increase(fraction: 4))
  }

  @Test
  func `snapshot uses rolling windows and midnight boundaries`() throws {
    let now = try Date("2026-09-01T12:00:00Z", strategy: .iso8601)
    let intervals = UsagePeriodIntervals(containing: now, calendar: UsageFixture.calendar)
    let rows: [(String, UInt64)] = [
      ("2026-07-03T23:59:59.999Z", 1_024),
      ("2026-07-04T00:00:00Z", 2),
      ("2026-08-02T23:59:59.999Z", 4),
      ("2026-08-03T00:00:00Z", 8),
      ("2026-08-25T23:59:59.999Z", 16),
      ("2026-08-26T00:00:00Z", 32),
      ("2026-08-31T23:59:59.999Z", 64),
      ("2026-09-01T00:00:00Z", 128),
      ("2026-09-01T23:59:59.999Z", 256),
      ("2026-09-02T00:00:00Z", 512),
    ]
    let records = try rows.map { date, tokens in
      UsageRecord.stub(
        processedTokens: tokens,
        costUSD: Decimal(tokens),
        at: try Date(date, strategy: .iso8601),
      )
    }

    let snapshot = makeSnapshot(records: [.codex: records], intervals: intervals)
    let codex = try #require(snapshot.providers[.codex])

    #expect(codex.periods[.today].total.processedTokens == 384)
    #expect(codex.periods[.last7Days].total.processedTokens == 480)
    #expect(codex.periods[.last30Days].total.processedTokens == 504)
    #expect(codex.dailyLast30Days.count == 30)
    try #expect(codex.dailyLast30Days.first?.date == Date("2026-08-03T00:00:00Z", strategy: .iso8601))
    #expect(codex.dailyLast30Days.filter { !$0.usage.isEmpty }.map(\.usage.processedTokens) == [8, 16, 32, 64, 384])
    #expect(codex.dailyLast30Days.map(\.usage).reduce(UsagePeriodSnapshot(), +) == codex.periods[.last30Days].total)
    #expect(snapshot.summary.last7Days.current == codex.periods[.last7Days].total)
    #expect(snapshot.summary.last7Days.costChange == .increase(fraction: 29))
    #expect(snapshot.summary.today.costChange == .increase(fraction: 5))
  }
}

extension UsageAggregationTests {
  @Test
  func `model breakdowns partition rolling periods for supported providers`() throws {
    let rows: [(String, ModelID, UInt64)] = [
      ("2026-08-25T12:00:00Z", "model-a", 10),
      ("2026-08-25T12:00:00Z", "model-b", 20),
      ("2026-08-24T12:00:00Z", "model-a", 30),
      ("2026-08-19T00:00:00Z", "model-b", 40),
      ("2026-08-18T23:59:59.999Z", "model-a", 50),
      ("2026-07-27T00:00:00Z", "model-b", 60),
      ("2026-07-26T23:59:59.999Z", "model-c", 70),
      ("2026-08-26T00:00:00Z", "model-c", 80),
    ]
    let expected: [(UsagePeriod, [UInt64])] = [
      (.today, [20, 10]),
      (.last7Days, [60, 40]),
      (.last30Days, [120, 90]),
    ]
    let records = try rows.map { date, model, tokens in
      UsageRecord.stub(
        model: model,
        processedTokens: tokens,
        costUSD: Decimal(tokens) / 100,
        at: try Date(date, strategy: .iso8601),
      )
    }
    for provider in Provider.allCases {
      let snapshot = makeSnapshot(records: [provider: records])
      let usage = try #require(snapshot.providers[provider])
      for (period, tokens) in expected {
        let models = usage.periods[period].models
        #expect(models.map(\.id) == ["model-b", "model-a"])
        #expect(models.map(\.usage.processedTokens) == tokens)
        #expect(models.map(\.usage.cost.usd) == tokens.map { Decimal($0) / 100 })
        #expect(models.map(\.usage).reduce(UsagePeriodSnapshot(), +) == usage.periods[period].total)
      }
    }
  }

  @Test
  func `model breakdowns sort by cost then identity instead of display name`() throws {
    let first = ModelID.routed(provider: "b", model: "first")
    let second = ModelID.routed(provider: "a", model: "second")
    let third = ModelID.routed(provider: "c", model: "third")
    let records = [
      UsageRecord.stub(model: first, processedTokens: 30, costUSD: 1),
      UsageRecord.stub(model: second, processedTokens: 10, costUSD: 1),
      UsageRecord.stub(model: third, processedTokens: 20, costUSD: 2),
    ]
    for ordered in [records, records.reversed()] {
      let snapshot = makeSnapshot(records: [.piAgent: ordered])
      let models = try #require(snapshot.providers[.piAgent]?.periods[.today].models)
      #expect(models.map(\.id) == [third, second, first])
      #expect(models.map(\.modelName) == ["third", "second", "first"])
    }
  }

  @Test
  func `daily models merge routes that share a name and partition each day`() throws {
    let yesterday = UsageFixture.timestamp.addingTimeInterval(-86_400)
    let records = [
      UsageRecord.stub(model: .routed(provider: "a", model: "shared"), processedTokens: 10, costUSD: 2),
      UsageRecord.stub(model: .routed(provider: "b", model: "shared"), processedTokens: 20, costUSD: 2),
      UsageRecord.stub(model: .routed(provider: "a", model: "single"), processedTokens: 40, costUSD: 3),
      UsageRecord.stub(processedTokens: 80, costUSD: 1),
      UsageRecord.stub(model: .routed(provider: "b", model: "shared"), processedTokens: 160, costUSD: 5, at: yesterday),
    ]
    let days = try #require(makeSnapshot(records: [.piAgent: records]).providers[.piAgent]).dailyLast30Days
    #expect(days.suffix(2).map { $0.models.map(\.modelName) } == [["shared"], ["shared", "single", "Unattributed"]])
    #expect(days.suffix(2).map { $0.models.map(\.usage.processedTokens) } == [[160], [30, 40, 80]])
    #expect(days.dropLast(2).allSatisfy { $0.models.isEmpty })
    for day in days {
      #expect(day.models.map(\.usage).reduce(UsagePeriodSnapshot(), +) == day.usage)
    }
  }

  @Test
  func `daily models rank equal costs by tokens then name`() {
    let records = [
      UsageRecord.stub(model: "a", processedTokens: 10, costUSD: 0),
      UsageRecord.stub(model: "c", processedTokens: 20, costUSD: 0),
      UsageRecord.stub(model: "b", processedTokens: 20, costUSD: 0),
    ]
    let snapshot = makeSnapshot(records: [.piAgent: records])
    #expect(snapshot.providers[.piAgent]?.dailyLast30Days.last?.models.map(\.modelName) == ["b", "c", "a"])
  }

  @Test
  func `model breakdowns keep cost only usage but exclude free turns`() throws {
    let snapshot = makeSnapshot(
      records: [
        .claude: [.stub(model: "search", processedTokens: 0, costUSD: 0.01)],
        .piAgent: [.stub(model: "free", processedTokens: 0, costUSD: 0)],
      ]
    )
    let models = try #require(snapshot.providers[.claude]?.periods[.today].models)
    #expect(models.map(\.id) == ["search"])
    #expect(models.map(\.usage.cost.usd) == [Decimal(string: "0.01")])
    #expect(models.map(\.usage.processedTokens) == [0])
    #expect(snapshot.providers[.piAgent]?.periods[.today].models == [])
  }

  private func makeSnapshot(
    records: [Provider: [UsageRecord]],
    intervals: UsagePeriodIntervals = UsagePeriodIntervals(containing: UsageFixture.timestamp, calendar: UsageFixture.calendar),
    modelName: (ModelID, Provider) -> String = { model, _ in model.name },
  ) -> UsageSnapshot {
    UsageAggregation(records: records, intervals: intervals).snapshot(modelName: modelName)
  }
}

extension UsageRecord {
  fileprivate static func stub(
    model: ModelID? = nil,
    processedTokens: UInt64,
    costUSD: Decimal,
    at eventDate: Date = UsageFixture.timestamp,
  ) -> Self {
    guard let cost = Picodollars(usd: costUSD) else {
      preconditionFailure("a stub costs a nonnegative amount")
    }
    return UsageRecord(
      timestamp: eventDate,
      processedTokens: processedTokens,
      cost: cost,
      model: model,
    )
  }
}
