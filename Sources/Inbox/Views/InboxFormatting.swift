import PanelUI
import SwiftUI

extension TodoPriority {
  var title: String {
    rawValue.capitalized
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
    case .normal: .panelLabel
    case .urgent: .panelOrange
    }
  }
}

extension InboxModel {
  var openSummary: String {
    let open = todos.filter { !$0.isCompleted }
    let counts = TodoPriority.allCases.reversed().compactMap { priority in
      let count = open.count { $0.priority == priority }
      return count > 0 ? "\(count) \(priority.rawValue)" : nil
    }
    return counts.isEmpty ? "No open todos" : counts.joined(separator: ", ")
  }
}
