import Testing

@testable import BreakReminder

struct BreakReminderFormattingTests {
  @Test
  func `time text uses hours only when needed`() {
    #expect(BreakReminderStatus.paused(remaining: 7_200).timeText == "2:00:00")
    #expect(BreakReminderStatus.running(remaining: 3_599.1).timeText == "1:00:00")
    #expect(BreakReminderStatus.running(remaining: 3_599).timeText == "59:59")
    #expect(BreakReminderStatus.expired.timeText == "00:00")
  }
}
