import Foundation
import Testing

struct SliceDependencyTests {
  @Test
  func `every slice names only what the slice graph allows`() throws {
    let root = URL(filePath: #filePath).appending(path: "../../../../Sources/Koogo").standardizedFileURL
    let paths = try FileManager.default.subpathsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".swift") }
    let sources = try Dictionary(
      uniqueKeysWithValues: paths.map { ($0, try String(contentsOf: root.appending(path: $0), encoding: .utf8)) }
    )

    #expect(SliceGraph.violations(in: sources) == [])
  }

  @Test
  func `names that cross the slice graph are reported`() {
    let violations = SliceGraph.violations(in: [
      "App/Models.swift": "struct Models { let usage: UsageModel; let page: Page }",
      "Panel/Page.swift": "struct Page { let card: UsageCard; let models: Models; let tabs: SettingsTabs }",
      "Settings/SettingsTabs.swift": "struct SettingsTabs { let card: UsageCard }",
      "Shared/Badge.swift": "struct Badge { let card: UsageCard }",
      "Usage/UsageModel.swift": "final class UsageModel { }",
      "Usage/Views/UsageCard.swift": "struct UsageCard { let badge: Badge }\nstruct Row { }",
      "Inbox/InboxPage.swift": #"struct InboxPage { let usage: UsageModel; let title = "\(UsageCard.title)" }"#,
      "Quota/Views/QuotaSection.swift": """
        // UsageCard would cross slices.
        struct QuotaSection {
          private struct Row { }
          @Environment(UsageModel.self) private var usage
          let rows: [Row]
          let page: Page
        }
        extension UsageCard { }
        """,
    ])

    #expect(violations == [
      "Inbox/InboxPage.swift names UsageCard from Usage",
      "Inbox/InboxPage.swift names UsageModel from Usage",
      "Panel/Page.swift names Models from App",
      "Panel/Page.swift names SettingsTabs from Settings",
      "Quota/Views/QuotaSection.swift names Page from Panel",
      "Quota/Views/QuotaSection.swift names UsageCard from Usage",
      "Shared/Badge.swift names UsageCard from Usage",
    ])
  }
}

/// reads top-level type names, so members added by extensions cross slices unseen.
private enum SliceGraph {
  static func violations(in sources: [String: String]) -> [String] {
    let declaration =
      /^(?<indent> *)(?<modifiers>(?:[@\w()]+ )*)(?:struct|class|enum|protocol|actor|typealias) (?<name>\w+)/
        .anchorsMatchLineEndings()
    var owners = [Substring: Substring]()
    for (path, source) in sources {
      for type in source.matches(of: declaration) where type.indent.isEmpty && !type.modifiers.contains("private") {
        owners[type.name] = slice(of: path)
      }
    }
    return sources.flatMap { path, source in
      let slice = slice(of: path)
      let code = source.replacing(/\/\/.*/, with: "")
      let namedOutsideEnvironment = typeNames(in: code.replacing(/@Environment\(\w+\.self\)/, with: ""))
      let declared = source.matches(of: declaration).map(\.name)
      return typeNames(in: code).subtracting(declared).compactMap { name -> String? in
        guard let owner = owners[name], owner != slice else {
          return nil
        }
        let isAllowed =
          switch (Role(slice), Role(owner)) {
          case (.app, _),
               (_, .shared),
               (.layout, .feature):
            true
          case (.feature, .feature):
            !namedOutsideEnvironment.contains(name)
          default:
            false
          }
        return isAllowed ? nil : "\(path) names \(name) from \(owner)"
      }
    }
    .sorted()
  }

  private enum Role {
    case app
    case layout
    case feature
    case shared

    init(_ slice: Substring) {
      self =
        switch slice {
        case "App": .app
        case "Panel",
             "Settings": .layout
        case "Shared": .shared
        default: .feature
        }
    }
  }

  private static func slice(of path: String) -> Substring {
    path.prefix { $0 != "/" }
  }

  private static func typeNames(in code: String) -> Set<Substring> {
    Set(code.matches(of: /\b[A-Z]\w*/).map(\.output))
  }
}
