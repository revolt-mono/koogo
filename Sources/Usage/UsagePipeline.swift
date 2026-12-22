import Foundation
import KoogoCore

package struct UsageReport: Sendable, Encodable {
  let ingestion: UsageIngestionStats

  package let snapshot: UsageSnapshot
}

package actor UsagePipeline {
  package init(
    home: URL = FileManager.default.homeDirectoryForCurrentUser,
    calendar: Calendar = .autoupdatingCurrent,
  ) {
    self.home = home
    self.calendar = calendar
  }

  package var largestLogPath: String? {
    store.logs.max { $0.value.metadata.size < $1.value.metadata.size }?.key
  }

  package func run(at date: Date, providers requested: [Provider]) -> UsageReport {
    let started = ContinuousClock.now
    let intervals = UsagePeriodIntervals(containing: date, calendar: calendar)
    let providers = Provider.allCases.filter {
      requested.contains($0) && FileManager.default.fileExists(atPath: $0.home(under: home).path)
    }

    let ingestion = store.refresh(
      roots: providers.flatMap { $0.logRoots(under: home) },
      since: intervals.last30Days.lowerBound,
    )
    let aggregation = UsageAggregation(records: ingestion.records, intervals: intervals)
    ingestion.stats.log(duration: ContinuousClock.now - started)
    let modelNames = UsageModelNames(providers: providers, under: home)
    return UsageReport(ingestion: ingestion.stats, snapshot: aggregation.snapshot(modelName: modelNames.name))
  }

  private let home: URL
  private let calendar: Calendar
  private var store = LogStore()
}
