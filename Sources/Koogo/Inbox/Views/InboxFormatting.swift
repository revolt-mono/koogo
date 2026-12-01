import SwiftUI

extension TodoPriority {
  var title: String {
    rawValue
  }

  var symbolName: String {
    switch self {
    case .backlog: "circle.dashed"
    case .normal: "circle"
    case .urgent: "exclamationmark.circle"
    }
  }

  var color: Color {
    switch self {
    case .backlog: .secondary
    case .normal: .blue
    case .urgent: .red
    }
  }
}

extension InboxModel {
  var openSummary: String {
    let open = todos.filter { !$0.isCompleted }
    let counts = TodoPriority.allCases.reversed().compactMap { priority in
      let count = open.count { $0.priority == priority }
      return count > 0 ? "\(count) \(priority.title)" : nil
    }
    return counts.isEmpty ? "no open todos" : counts.joined(separator: ", ")
  }
}
