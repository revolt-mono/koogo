// swift-tools-version: 6.4

import PackageDescription

let subprocess = Target.Dependency.product(name: "Subprocess", package: "swift-subprocess")

let modules: [Target] = [
  .target(name: "KoogoCore"),
  .target(name: "ProcessKit"),
  .target(name: "PanelUI", dependencies: [.product(name: "Shimmer", package: "SwiftUI-Shimmer")]),

  .target(name: "Activity", dependencies: ["KoogoCore", "PanelUI", "ProcessKit"]),
  .target(name: "BreakReminder", dependencies: ["KoogoCore", "PanelUI"]),
  .target(name: "Inbox", dependencies: ["KoogoCore", "PanelUI"]),
  .target(name: "KeepAwake", dependencies: ["KoogoCore"]),
  .target(name: "Mouse", dependencies: ["KoogoCore"]),
  .target(name: "Providers", dependencies: ["KoogoCore", "PanelUI"]),
  .target(name: "QuickActions", dependencies: ["KoogoCore", "PanelUI", "ProcessKit", subprocess]),
  .target(name: "Quota", dependencies: ["KoogoCore", "PanelUI", subprocess]),
  .target(name: "Update", dependencies: ["PanelUI", .product(name: "Sparkle", package: "Sparkle")]),
  .target(
    name: "Usage",
    dependencies: ["KoogoCore", "PanelUI", "CZstd"],
    resources: [.process("Resources")],
  ),

  .target(
    name: "Panel",
    dependencies: [
      "Activity",
      "BreakReminder",
      "Inbox",
      "KoogoCore",
      "PanelUI",
      "Providers",
      "QuickActions",
      "Quota",
      "Update",
      "Usage",
    ],
  ),
  .target(name: "Settings", dependencies: ["BreakReminder", "KeepAwake", "Mouse", "Providers", "Update"]),
]

let package = Package(
  name: "Koogo",
  platforms: [
    .macOS(.v26)
  ],
  products: [
    .executable(name: "Koogo", targets: ["Koogo"])
  ],
  dependencies: [
    // upstream tags lag the style guide.
    .package(url: "https://github.com/airbnb/swift", revision: "341e15448fce4c28aa8d36af171f39ab98b2913b"),
    .package(url: "https://github.com/markiv/SwiftUI-Shimmer.git", from: "1.5.1"),
    .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.9.6"),
    .package(url: "https://github.com/swiftlang/swift-subprocess.git", from: "1.0.1"),
  ],
  targets: modules + [
    // zstd's single-file decoder reads compressed codex rollouts; macos ships no zstd library.
    .target(name: "CZstd", exclude: ["LICENSE"]),
    .executableTarget(
      name: "Koogo",
      dependencies: [
        "Activity",
        "BreakReminder",
        "Inbox",
        "KeepAwake",
        "KoogoCore",
        "Mouse",
        "Panel",
        "PanelUI",
        "ProcessKit",
        "Providers",
        "Quota",
        "Settings",
        "Update",
        "Usage",
      ],
      exclude: ["Resources/Koogo.icon"],
    ),
    .testTarget(
      name: "KoogoTests",
      dependencies: ["Koogo"] + modules.map { .target(name: $0.name) },
      exclude: ["Support/launcher"],
    ),
  ],
)
