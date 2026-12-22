import Foundation

enum TodoPriority: String, CaseIterable, Codable {
  case backlog
  case normal
  case urgent

  var title: String {
    rawValue.capitalized
  }
}

struct TodoText: RawRepresentable, Codable, Equatable {
  init?(rawValue: String) {
    let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      return nil
    }
    self.rawValue = trimmed
  }

  let rawValue: String
}

struct Todo: Codable, Equatable, Identifiable {
  let id: UUID
  var text: TodoText
  var priority: TodoPriority
  var isCompleted = false
}
