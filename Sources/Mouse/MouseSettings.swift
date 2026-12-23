struct MouseSettings: Codable, Equatable {
  init(lineByLineApps: [String] = []) {
    self.lineByLineApps = lineByLineApps
  }

  static let terminalApps = [
    "com.apple.Terminal",
    "com.mitchellh.ghostty",
    "com.googlecode.iterm2",
    "net.kovidgoyal.kitty",
    "dev.warp.Warp-Stable",
    "com.github.wez.wezterm",
    "org.alacritty",
    "co.zeit.hyper",
    "org.tabby",
    "com.raphamorim.rio",
  ]

  var isEnabled = false
  var wheelStep = WheelStep.default
  var direction = ScrollDirection.standard
  var isOptionPrecisionEnabled = false
  private(set) var lineByLineApps: [String]
  var isLookUpEnabled = true

  mutating func addLineByLineApps(_ bundleIDs: some Sequence<String>) {
    for bundleID in bundleIDs where !lineByLineApps.contains(bundleID) {
      lineByLineApps.append(bundleID)
    }
  }

  mutating func removeLineByLineApp(_ bundleID: String) {
    lineByLineApps.removeAll { $0 == bundleID }
  }
}

enum WheelStep: Int, Codable {
  case slow
  case `default`

  var lines: Int64 {
    switch self {
    case .slow: 2
    case .default: 3
    }
  }
}

enum ScrollDirection: Int, Codable {
  case standard
  case natural
}
