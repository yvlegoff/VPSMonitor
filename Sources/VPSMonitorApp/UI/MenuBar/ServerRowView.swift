import SwiftUI

/// Control Center-style server row: leading status glyph, name + quiet metric
/// subtitle, trailing sparkline and chevron. Hover highlight comes from MenuRow.
struct ServerRowView: View {
    let snapshot: ServerSnapshot
    var onTap: () -> Void = {}

    var body: some View {
        MenuRow(action: onTap) {
            HStack(spacing: Theme.Spacing.md) {
                StatusIconTile(systemImage: "server.rack", color: snapshot.health.color)

                VStack(alignment: .leading, spacing: 1) {
                    Text(snapshot.server.name)
                        .font(Theme.Font.rowTitle)
                        .foregroundStyle(.primary)
                    subtitle
                }

                Spacer(minLength: Theme.Spacing.sm)

                if snapshot.metrics != nil {
                    SparklineView(samples: snapshot.cpuHistory.samples.map(\.value), color: snapshot.health.color)
                        .frame(width: 44, height: 18)
                        .opacity(0.9)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    @ViewBuilder private var subtitle: some View {
        if let metrics = snapshot.metrics {
            HStack(spacing: Theme.Spacing.md) {
                metricText("CPU", metrics.cpuPercent)
                metricText("RAM", metrics.ramUsedPercent)
                metricText("SSD", metrics.diskUsedPercent)
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
        } else if snapshot.lastError != nil {
            Text("Injoignable")
                .font(Theme.Font.caption)
                .foregroundStyle(.red)
        } else {
            Text("Chargement…")
                .font(Theme.Font.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func metricText(_ label: String, _ percent: Double) -> some View {
        (Text(label + " ").foregroundStyle(.secondary)
            + Text("\(Int(percent))%").foregroundStyle(color(for: percent)))
            .font(Theme.Font.caption.monospacedDigit())
    }

    private func color(for percent: Double) -> Color {
        switch percent {
        case ..<75: .secondary
        case ..<90: .orange
        default: .red
        }
    }
}
