import SwiftUI

/// Menu bar icon that reflects aggregate infra health at a glance —
/// this is the "3 seconds of attention" surface.
struct MenuBarIconView: View {
    let overallHealth: HealthLevel

    var body: some View {
        Image(systemName: "waveform.path.ecg")
            .symbolRenderingMode(.palette)
            .foregroundStyle(overallHealth.color, .primary)
    }
}
