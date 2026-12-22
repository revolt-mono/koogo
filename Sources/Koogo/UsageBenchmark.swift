import CryptoKit
import Darwin
import Foundation
import KoogoCore
import ProcessKit
import Usage

enum UsageBenchmark {
  /// only a copied home has its largest log touched, to time rereading one long session.
  static func run(homeCopy: URL?) async throws -> Data {
    let pipeline = UsagePipeline(home: homeCopy ?? FileManager.default.homeDirectoryForCurrentUser)
    let date = Date.now
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let (cold, report) = await measureRefresh(of: pipeline, at: date)
    let unchanged = await measureRefresh(of: pipeline, at: date).phase
    var largestLogChanged: Phase?
    if homeCopy != nil, let path = await pipeline.largestLogPath {
      try FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: path)
      largestLogChanged = await measureRefresh(of: pipeline, at: date).phase
    }
    let output = Output(
      digest: SHA256.hash(data: try encoder.encode(report.snapshot)).map { String(format: "%02x", $0) }.joined(),
      cold: cold,
      unchanged: unchanged,
      largestLogChanged: largestLogChanged,
      rebuild: await measureRefresh(of: pipeline, at: date.addingTimeInterval(86_400)).phase,
    )
    return try encoder.encode(output)
  }

  private struct Phase: Encodable {
    let instructions: UInt64
    let milliseconds: Int
    let footprintBytes: UInt64
    let peakFootprintBytes: UInt64
  }

  private struct Output: Encodable {
    let digest: String
    let cold: Phase
    let unchanged: Phase
    let largestLogChanged: Phase?
    let rebuild: Phase
  }

  private static func measureRefresh(
    of pipeline: UsagePipeline,
    at date: Date,
  ) async -> (phase: Phase, report: UsageReport) {
    let startInstructions = resourceUsage().ri_instructions
    let started = ContinuousClock.now
    let report = await pipeline.run(at: date, providers: Provider.allCases)
    let usage = resourceUsage()
    let phase = Phase(
      instructions: usage.ri_instructions - startInstructions,
      milliseconds: Int((ContinuousClock.now - started) / .milliseconds(1)),
      footprintBytes: usage.ri_phys_footprint,
      peakFootprintBytes: usage.ri_lifetime_max_phys_footprint,
    )
    return (phase, report)
  }

  private static func resourceUsage() -> rusage_info_v4 {
    guard let usage = LibProc.resourceUsage(of: getpid()) else {
      preconditionFailure("a process can always read its own resource usage")
    }
    return usage
  }
}
