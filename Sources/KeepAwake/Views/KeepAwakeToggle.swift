import SwiftUI

package struct KeepAwakeToggle: View {
  package init() { }

  package var body: some View {
    @Bindable var keepAwake = keepAwake

    Toggle(isOn: $keepAwake.isEnabled) {
      Text("Keep Awake")
      Text("Keeps the display and Mac from sleeping while idle.")
    }
  }

  @Environment(KeepAwakeModel.self) private var keepAwake
}
