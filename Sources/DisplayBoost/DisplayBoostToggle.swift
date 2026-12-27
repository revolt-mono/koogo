import SwiftUI

package struct DisplayBoostToggle: View {
  package init() { }

  package var body: some View {
    @Bindable var displayBoost = displayBoost

    Toggle(isOn: $displayBoost.isEnabled) {
      Text("Juicy GPU")
      Text("Keeps the GPU active while you use an external display on power. Adds about 15 W.")
    }
  }

  @Environment(DisplayBoostModel.self) private var displayBoost
}
