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
            .scaledFont(.system(size: 12))

          Spacer(minLength: 0)

          switch status {
          case .idle(_, let count?, _):
            Text(count, format: .number)
              .scaledFont(.panelFigure)
              .monospacedDigit()

          case .busy:
            ProgressView()
              .controlSize(.mini)
              .scaleEffect(panelScale, anchor: .trailing)

          case .idle(_, nil, _),
               .failed:
            EmptyView()
          }
        }
        .frame(height: 16 * panelScale)

        Spacer(minLength: 0)

        VStack(alignment: .leading, spacing: 2 * panelScale) {
          Text(title)
            .scaledFont(.panelTitle)

          Text(status.detail)
            .foregroundStyle(status.isFailure ? Color.panelOrange : .panelLabel.opacity(0.6))
            .lineLimit(1)
        }
      }
      .padding(10 * panelScale)
      .frame(maxWidth: .infinity, alignment: .leading)
      .frame(height: 80 * panelScale)
      .contentShape(shape)
    }
    .buttonStyle(.panel)
    .disabled(!isEnabled)
    .background(isEnabled ? .clear : Color.panelCard, in: shape)
    .glassEffect(isEnabled ? .regular.interactive() : .identity, in: shape)
    .tooltip(status.help)
    .onAppear(perform: model.refresh)
    .onDisappear(perform: model.cancel)
  }

  @Environment(\.panelScale) private var panelScale

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: 10 * panelScale)
  }
}
