import SwiftUI

/// Apple Control Center-style icon: a solid filled circle in the semantic color
/// with a white SF Symbol on top — exactly like the Wi-Fi / Hotspot rows.
struct StatusIconTile: View {
    let systemImage: String
    let color: Color
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Circle().fill(color)
            Image(systemName: systemImage)
                .font(.system(size: size * 0.5, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}
