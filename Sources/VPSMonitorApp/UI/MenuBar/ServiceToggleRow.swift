import SwiftUI

/// Control Center-style service row: leading colored glyph, name, quiet detail,
/// trailing ON/OFF pill. Read-only status (not an actual toggle).
struct ServiceToggleRow: View {
    let service: ServiceStatus

    var body: some View {
        MenuRow {
            HStack(spacing: Theme.Spacing.md) {
                StatusIconTile(systemImage: glyph, color: service.health == .healthy ? .blue : service.health.color)

                VStack(alignment: .leading, spacing: 1) {
                    Text(service.name.capitalized)
                        .font(Theme.Font.rowTitle)
                    if let detail = service.detail {
                        Text(detail)
                            .font(Theme.Font.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Text(service.isRunning ? "ON" : "OFF")
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(service.health.color.opacity(0.18), in: Capsule())
                    .foregroundStyle(service.health.color)
            }
        }
    }

    private var glyph: String {
        switch service.name.lowercased() {
        case "nginx": "network"
        case "docker": "shippingbox.fill"
        case "postgres", "postgresql": "cylinder.split.1x2.fill"
        case "redis": "bolt.fill"
        case "pm2": "gearshape.2.fill"
        default: service.isRunning ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
        }
    }
}
