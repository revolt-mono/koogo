import os

extension Logger {
  package static let usage = Logger(subsystem: subsystem, category: "usage")
  package static let quota = Logger(subsystem: subsystem, category: "quota")
  package static let activity = Logger(subsystem: subsystem, category: "activity")
  package static let mouse = Logger(subsystem: subsystem, category: "mouse")
  package static let keepAwake = Logger(subsystem: subsystem, category: "keep-awake")
  package static let displayBoost = Logger(subsystem: subsystem, category: "display-boost")
  package static let breakReminder = Logger(subsystem: subsystem, category: "break-reminder")

  static let app = Logger(subsystem: subsystem, category: "app")

  private static let subsystem = "com.revolt.koogo"
}
