import Foundation
import KoogoCore

struct UsageAggregation {
  init(records: [Provider: [UsageRecord]], intervals: UsagePeriodIntervals) {
    dayStarts = intervals.last30DayStarts
    dailyUsage = records.mapValues { DailyUsage(records: $0, intervals: intervals) }
  }

  func snapshot(modelName: (ModelID, Provider) -> String) -> UsageSnapshot {
    var providers = [Provider: ProviderUsageSnapshot]()
    var totals = Array(repeating: UsagePeriodSnapshot(), count: dayStarts.count)
    for (provider, daily) in dailyUsage {
      providers[provider] = daily.snapshot(dayStarts: dayStarts) { modelName($0, provider) }
      for day in totals.indices {
        totals[day] = totals[day] + daily.totals[day]
      }
    }

    func comparison(_ period: UsagePeriod) -> UsageSummaryPeriodSnapshot {
      let days = period.dayCount
      return UsageSummaryPeriodSnapshot(
        current: totals[..<days].reduce(UsagePeriodSnapshot(), +),
        previous: totals[days..<2 * days].reduce(UsagePeriodSnapshot(), +),
      )
    }
    return UsageSnapshot(
      summary: UsageSummarySnapshot(today: comparison(.today), last7Days: comparison(.last7Days)),
      providers: providers,
    )
  }

  private let dayStarts: [Date]
  private let dailyUsage: [Provider: DailyUsage]
}

private struct DailyUsage {
  init(records: [UsageRecord], intervals: UsagePeriodIntervals) {
    let empty = Array(repeating: UsagePeriodSnapshot(), count: intervals.last30DayStarts.count)
    var byModel = [ModelID?: [UsagePeriodSnapshot]]()
    for record in records {
      guard let day = intervals.last30DayIndex(containing: record.timestamp) else { continue }
      byModel[record.model, default: empty][day].add(record)
    }
    self.byModel = byModel
    totals = byModel.values.reduce(into: empty) { totals, days in
      for day in days.indices {
        totals[day] = totals[day] + days[day]
      }
    }
  }

  let totals: [UsagePeriodSnapshot]

  func snapshot(dayStarts: [Date], named name: (ModelID) -> String) -> ProviderUsageSnapshot {
    ProviderUsageSnapshot(
      periods: EnumMap { period in
        let days = 0..<period.dayCount
        return ProviderUsagePeriodSnapshot(
          total: totals[days].reduce(UsagePeriodSnapshot(), +),
          models: models(days: days, named: name),
        )
      },
      dailyLast30Days: dayStarts.enumerated().reversed().map { day, date in
        UsageDaySnapshot(date: date, usage: totals[day], models: models(on: day, named: name))
      },
    )
  }

  private let byModel: [ModelID?: [UsagePeriodSnapshot]]

  private func models(on day: Int, named name: (ModelID) -> String) -> [DailyModelUsageSnapshot] {
    let routes = models(days: day..<day + 1, named: name).lazy.map { ($0.modelName, $0.usage) }
    return Dictionary(routes, uniquingKeysWith: +)
      .map { DailyModelUsageSnapshot(modelName: $0, usage: $1) }
      .sorted { lhs, rhs in
        (lhs.usage.cost, lhs.usage.processedTokens, rhs.modelName) > (rhs.usage.cost, rhs.usage.processedTokens, lhs.modelName)
      }
  }

  private func models(days: Range<Int>, named name: (ModelID) -> String) -> [ModelUsageSnapshot] {
    byModel.compactMap { model, usageByDay in
      let usage = usageByDay[days].reduce(UsagePeriodSnapshot(), +)
      guard !usage.isEmpty else { return nil }
      return ModelUsageSnapshot(id: model, modelName: model.map(name) ?? "Unattributed", usage: usage)
    }
    .sorted { lhs, rhs in
      if lhs.usage.cost == rhs.usage.cost {
        (lhs.id ?? "") < (rhs.id ?? "")
      } else {
        lhs.usage.cost > rhs.usage.cost
      }
    }
  }
}
