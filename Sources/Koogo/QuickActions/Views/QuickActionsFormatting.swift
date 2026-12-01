extension LingeringApps {
  var summary: String {
    values.lazy.map { app in
      "\(app.name) (\(Set(app.processes.map(\.name)).sorted().joined(separator: ", ")))"
    }
    .joined(separator: ", ")
  }
}

extension OrphanedAgentProcesses {
  var summary: String {
    OrphanedAgentProcess.providers.compactMap { provider in
      let count = values.count { $0.provider == provider }
      return count > 0 ? "\(count) \(provider.title.lowercased())" : nil
    }
    .joined(separator: ", ")
  }
}
