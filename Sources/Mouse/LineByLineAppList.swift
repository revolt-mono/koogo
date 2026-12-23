import AppKit
import KoogoCore
import os
import SwiftUI

struct LineByLineAppList: View {
  var body: some View {
    Text("Each notch scrolls one line in these apps. Hold Option to use the wheel step.")
      .foregroundStyle(.secondary)

    List(mouse.settings.lineByLineApps, id: \.self, selection: $selection) { bundleID in
      LineByLineAppRow(bundleID: bundleID)
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .scrollDisabled(true)
    .environment(\.defaultMinListRowHeight, Self.rowHeight)
    .frame(height: Self.rowHeight * CGFloat(mouse.settings.lineByLineApps.count))
    .onDeleteCommand(perform: removeSelection)

    HStack(spacing: 4) {
      AppListEditButton(title: "Add App", systemImage: "plus") {
        isChoosingApps = true
      }

      Divider()
        .frame(height: 12)

      AppListEditButton(title: "Remove App", systemImage: "minus", action: removeSelection)
        .disabled(selection == nil)

      Spacer()
    }
    .labelStyle(.iconOnly)
    .buttonStyle(.borderless)
    .fileImporter(
      isPresented: $isChoosingApps,
      allowedContentTypes: [.application],
      allowsMultipleSelection: true,
      onCompletion: didChooseApps,
    )
    .fileDialogDefaultDirectory(.applicationDirectory)
  }

  private static let rowHeight: CGFloat = 32

  @Environment(MouseModel.self) private var mouse
  @State private var selection: String?
  @State private var isChoosingApps = false

  private func removeSelection() {
    guard let selection else {
      return
    }
    mouse.settings.removeLineByLineApp(selection)
    self.selection = nil
  }

  private func didChooseApps(_ result: Result<[URL], any Error>) {
    switch result {
    case .success(let apps):
      mouse.settings.addLineByLineApps(apps.compactMap { Bundle(url: $0)?.bundleIdentifier })
    case .failure(let error):
      Logger.mouse.error("couldn't choose line-by-line apps: \(error, privacy: .public)")
    }
  }
}

private struct AppListEditButton: View {
  let title: LocalizedStringKey
  let systemImage: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .frame(width: 20, height: 20)
        .contentShape(.rect)
    }
  }
}

private struct LineByLineAppRow: View {
  let bundleID: String

  var body: some View {
    let location = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)

    HStack(spacing: 8) {
      Image(
        nsImage: location.map { NSWorkspace.shared.icon(forFile: $0.path) }
          ?? NSWorkspace.shared.icon(for: .application)
      )
      .resizable()
      .frame(width: 24, height: 24)

      Text(location.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID)
    }
  }
}
