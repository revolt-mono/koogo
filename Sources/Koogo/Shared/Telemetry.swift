import os

extension Logger {
  static let app = Logger(subsystem: subsystem, category: "app")
  static let usage = Logger(subsystem: subsystem, category: "usage")
  static let quota = Logger(subsystem: subsystem, category: "quota")
  static let activity = Logger(subsystem: subsystem, category: "activity")
  static let mouse = Logger(subsystem: subsystem, category: "mouse")
  static let keepAwake = Logger(subsystem: subsystem, category: "keep-awake")
  static let breakReminder = Logger(subsystem: subsystem, category: "break-reminder")

  private static let subsystem = "com.revolt.koogo"
}
