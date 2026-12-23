import AppKit
import Carbon.HIToolbox
import Darwin
import Synchronization
import Testing

@testable import Mouse

struct ScrollRewriterTests {
  @Test
  func `notches rewrite in place to the step on their own axis`() throws {
    let vertical = try CGEvent.wheel(verticalDelta: 42)
    let horizontal = try CGEvent.wheel(horizontalDelta: -9)

    #expect(rewriter.rewrite(vertical, rules: .defaults) == .deliver)
    #expect(vertical.getIntegerValueField(.scrollWheelEventDeltaAxis1) == 3)
    #expect(vertical.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 0)
    #expect(vertical.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1) == 3 * 65_536)
    #expect(vertical.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 48)

    #expect(rewriter.rewrite(horizontal, rules: .defaults) == .deliver)
    #expect(horizontal.getIntegerValueField(.scrollWheelEventDeltaAxis1) == 0)
    #expect(horizontal.getIntegerValueField(.scrollWheelEventDeltaAxis2) == -3)
    #expect(horizontal.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == -48)
  }

  @Test(arguments: [false, true])
  func `direction follows the wheel whatever the system natural scrolling preference`(
    isSystemNatural: Bool
  ) throws {
    for (direction, lines) in [(.standard, 3), (.natural, -3)] as [(ScrollDirection, Int64)] {
      let event = try CGEvent.wheel(verticalDelta: isSystemNatural ? -1 : 1)
      event.setIntegerValueField(.scrollWheelEventIsInvertedFromDevice, value: isSystemNatural ? 1 : 0)
      var settings = MouseSettings()
      settings.direction = direction

      _ = rewriter.rewrite(event, rules: InputRules(settings: settings, lineByLineProcesses: []))
      #expect(event.getIntegerValueField(.scrollWheelEventDeltaAxis1) == lines)
      #expect(try #require(NSEvent(cgEvent: event)).isDirectionInvertedFromDevice == (direction == .natural))
    }
  }

  @Test
  func `line by line follows the process the event targets`() throws {
    let rules = InputRules(settings: MouseSettings(), lineByLineProcesses: [501])
    for (target, lines) in [(501, 1), (502, 3)] as [(Int64, Int64)] {
      let event = try CGEvent.wheel(verticalDelta: 1)
      event.setIntegerValueField(.eventTargetUnixProcessID, value: target)

      #expect(rewriter.rewrite(event, rules: rules) == .deliver)
      #expect(event.getIntegerValueField(.scrollWheelEventDeltaAxis1) == lines)
    }
  }

  @Test
  func `continuous and phased scrolling passes through untouched`() throws {
    let fields: [CGEventField] = [
      .scrollWheelEventIsContinuous,
      .scrollWheelEventScrollPhase,
      .scrollWheelEventMomentumPhase,
    ]
    for field in fields {
      let event = try CGEvent.wheel(verticalDelta: 1)
      event.setIntegerValueField(field, value: 1)

      #expect(rewriter.rewrite(event, rules: .defaults) == .deliver)
      #expect(event.getIntegerValueField(.scrollWheelEventDeltaAxis1) == 1)
    }
  }

  @Test
  func `diagonal and zero wheel events drop`() throws {
    for event in [try CGEvent.wheel(verticalDelta: 1, horizontalDelta: 1), try CGEvent.wheel()] {
      #expect(rewriter.rewrite(event, rules: .defaults) == .drop)
    }
  }

  @Test
  func `option precision strips option from the notch and wraps it in a release and restore`() throws {
    let rightOption = CGEventFlags(rawValue: UInt64(NX_DEVICERALTKEYMASK))
    for (sideFlag, keyCode) in [(rightOption, kVK_RightOption), (CGEventFlags(), kVK_Option)] as [(CGEventFlags, Int)] {
      let heldFlags = sideFlag.union(.maskAlternate)
      let event = try CGEvent.wheel(horizontalDelta: 1)
      event.flags = heldFlags.union(.maskShift)
      event.timestamp = 1234

      let (released, restored) = try #require(rewriter.rewrite(event, rules: .optionPrecision).surroundingEvents)

      #expect(event.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 1)
      #expect(event.flags == .maskShift)
      #expect(released.flags == .maskShift)
      #expect(restored.flags == heldFlags.union(.maskShift))
      for change in [released, restored] {
        #expect(change.type == .flagsChanged)
        #expect(change.timestamp == 1234)
        #expect(change.getIntegerValueField(.keyboardEventKeycode) == Int64(keyCode))
      }
    }
  }

  /// macos disables event taps that respond late to system-wide scrolling.
  @Test
  func `rewriting never allocates`() async {
    await #expect(processExitsWith: .success) {
      let rewriter = ScrollRewriter()
      let notch = try CGEvent.wheel(verticalDelta: 1)
      let optionNotch = try CGEvent.wheel(verticalDelta: 1)
      optionNotch.flags = [.maskAlternate]
      let diagonal = try CGEvent.wheel(verticalDelta: 1, horizontalDelta: 1)
      let continuous = try CGEvent.wheel(verticalDelta: 1)
      continuous.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
      let rules = Mutex(InputRules.optionPrecision)
      _ = rewriter.rewrite(optionNotch, rules: .optionPrecision)

      var remaining = 1_000
      var stripped = 0
      // range-based for loops allocate per step in unoptimized builds.
      let count = AllocationCounter.count {
        while remaining > 0 {
          remaining -= 1
          let rules = rules.withLock { $0 }
          _ = rewriter.rewrite(notch, rules: rules)
          optionNotch.flags = .maskAlternate
          if rewriter.rewrite(optionNotch, rules: rules).surroundingEvents != nil {
            stripped += 1
          }
          _ = rewriter.rewrite(diagonal, rules: rules)
          _ = rewriter.rewrite(continuous, rules: rules)
        }
      }

      #expect(count == 0)
      #expect(stripped == 1_000)
    }
  }

  private let rewriter = ScrollRewriter()
}

extension EventDisposition {
  fileprivate var surroundingEvents: (CGEvent, CGEvent)? {
    if case .deliverBetween(let before, let after) = self {
      (before, after)
    } else {
      nil
    }
  }
}

extension InputRules {
  fileprivate static let defaults = InputRules(settings: MouseSettings(), lineByLineProcesses: [])

  fileprivate static var optionPrecision: InputRules {
    var settings = MouseSettings()
    settings.isOptionPrecisionEnabled = true
    return InputRules(settings: settings, lineByLineProcesses: [501])
  }
}

extension CGEvent {
  fileprivate static func wheel(verticalDelta: Int32 = 0, horizontalDelta: Int32 = 0) throws -> CGEvent {
    let event = try #require(
      CGEvent(
        scrollWheelEvent2Source: nil,
        units: .line,
        wheelCount: horizontalDelta == 0 ? 1 : 2,
        wheel1: verticalDelta,
        wheel2: horizontalDelta,
        wheel3: 0,
      )
    )
    // new events inherit the modifiers held on the keyboard.
    event.flags = []
    return event
  }
}

/// counts allocations on the calling thread through malloc's logging hook: https://github.com/apple-oss-distributions/libmalloc.
private enum AllocationCounter {
  static func count(_ body: () -> Void) -> Int {
    guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "malloc_logger") else {
      preconditionFailure("libmalloc exports malloc_logger")
    }
    let logger = symbol.assumingMemoryBound(to: MallocLogger?.self)
    let previous = logger.pointee
    countedThread = pthread_self()
    allocationCount.store(0, ordering: .relaxed)
    logger.pointee = { type, _, _, _, _, _ in
      guard
        type & AllocationCounter.mallocLogTypeAllocate != 0,
        let countedThread = AllocationCounter.countedThread,
        pthread_equal(pthread_self(), countedThread) != 0
      else {
        return
      }
      AllocationCounter.allocationCount.add(1, ordering: .relaxed)
    }
    body()
    logger.pointee = previous
    return allocationCount.load(ordering: .relaxed)
  }

  private typealias MallocLogger = @convention(c) (UInt32, UInt, UInt, UInt, UInt, UInt32) -> Void

  private static let mallocLogTypeAllocate: UInt32 = 2
  private nonisolated(unsafe) static var countedThread: pthread_t?
  private static let allocationCount = Atomic(0)
}
