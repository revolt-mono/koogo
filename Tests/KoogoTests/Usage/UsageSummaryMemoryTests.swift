import AppKit
import Foundation
import ProcessKit
import SwiftUI
import Testing

@testable import Usage

struct UsageSummaryMemoryTests {
  @Test(
    .enabled(
      if: ProcessInfo.processInfo.environment["KOOGO_MEMORY_TESTS"] == "1",
      "Opens a window for 14 seconds; run with KOOGO_MEMORY_TESTS=1.",
    ),
    .disabled(
      if: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
      "Numeric transitions require Reduce Motion to be off.",
    ),
  )
  func `text transitions keep footprint and retained heap bounded`() async {
    await #expect(processExitsWith: .success) { @MainActor in
      let window = NSWindow.offscreen(hosting: AnyView(summaryView(step: 0)), size: CGSize(width: 320, height: 190))
      window.setFrameOrigin(CGPoint(x: 100, y: 100))
      window.orderFront(nil)
      let host = try #require(window.contentView as? NSHostingView<AnyView>)
      try await Task.sleep(for: .seconds(1))
      let heapBefore = MemoryMeasurement.allocatedHeapBytes()
      let footprintBefore = try physicalFootprint()

      var footprintDuringTransitions: UInt64 = 0
      for step in 1...32 {
        host.rootView = AnyView(summaryView(step: step))
        try await Task.sleep(for: .milliseconds(100))
        footprintDuringTransitions = max(footprintDuringTransitions, try physicalFootprint())
        try await Task.sleep(for: .milliseconds(300))
      }
      // gpu scratch buffers for rasterized transitions count toward the footprint but not the live heap.
      #expect(footprintDuringTransitions < footprintBefore + 32 * 1_024 * 1_024)
      #expect(MemoryMeasurement.allocatedHeapBytes() < heapBefore + 16 * 1_024 * 1_024)
    }
  }
}

private func physicalFootprint() throws -> UInt64 {
  try #require(LibProc.resourceUsage(of: getpid())).ri_phys_footprint
}

@MainActor
private func summaryView(step: Int) -> some View {
  let period = UsageSummaryPeriodSnapshot(
    current: UsagePeriodSnapshot(
      processedTokens: UInt64(12_340_000 + step * 87_321),
      cost: Picodollars(nanodollars: UInt64(12_400 + step * 13) * 10_000_000),
    ),
    previous: UsagePeriodSnapshot(processedTokens: 0, cost: Picodollars(nanodollars: 105_000_000_000)),
  )
  return UsageSummaryView(summary: UsageSummarySnapshot(today: period, last7Days: period))
    .fontDesign(.rounded)
}
