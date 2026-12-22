import PanelUI
import SwiftUI

struct QuickActionTile<Targets: Sendable>: View {
  let model: QuickActionModel<Targets>
  let title: String
  let systemImage: String
  let status: (QuickActionModel<Targets>.Phase) -> QuickActionStatus

  var body: some View {
    let status = status(model.phase)
    let activate = model.activate
    let isEnabled = activate != nil

    Button {
      activate?()
    } label: {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 0) {
          Image(systemName: systemImage)
            .font(.system(size: 12))

          Spacer(minLength: 0)

          switch status {
          case .idle(_, let count?, _):
            Text(count, format: .number)
              .font(.panelFigure)
              .monospacedDigit()

          case .busy:
            ProgressView()
              .controlSize(.mini)

          case .idle(_, nil, _),
               .failed:
            EmptyView()
          }
        }
        .frame(height: 16)

        Spacer(minLength: 0)

        VStack(alignment: .leading, spacing: 2) {
          Text(title)
            .font(.panelTitle)

          Text(status.detail)
            .foregroundStyle(status.isFailure ? Color.panelOrange : .panelLabel.opacity(0.6))
            .lineLimit(1)
        }
      }
      .opacity(isEnabled ? 1 : 0.5)
      .padding(10)
      .frame(maxWidth: .infinity, alignment: .leading)
      .frame(height: 80)
      .contentShape(shape)
      .background(isEnabled ? .clear : Color.panelCard, in: shape)
      .glassEffect(isEnabled ? .regular.interactive() : .identity, in: shape)
    }
    .buttonStyle(TileButtonStyle())
    .disabled(!isEnabled)
    .tooltip(status.help)
    .onAppear(perform: model.refresh)
    .onDisappear(perform: model.cancel)
  }

  private let shape = RoundedRectangle(cornerRadius: 10)
}

/// the plain style dims the whole label when disabled.
private struct TileButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
  }
}
