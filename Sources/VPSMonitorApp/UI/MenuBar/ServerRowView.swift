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
                    temperatures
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

    /// Second subtitle line, present only on bare metal — a VM reports no
    /// sensor at all, so the row keeps its original two-line shape. The
    /// thermometer marks the whole line as temperatures, which is what lets
    /// "CPU" appear again here without reading as a second load figure.
    @ViewBuilder private var temperatures: some View {
        if let metrics = snapshot.metrics,
           metrics.cpuTempCelsius != nil || metrics.nvmeTempCelsius != nil {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "thermometer.medium")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                HStack(spacing: Theme.Spacing.md) {
                    if let temp = metrics.cpuTempCelsius {
                        tempText("CPU", temp, SystemMetrics.TempLimit.cpu)
                    }
                    if let temp = metrics.nvmeTempCelsius {
                        tempText("NVMe", temp, SystemMetrics.TempLimit.nvme)
                    }
                }
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func metricText(_ label: String, _ percent: Double) -> some View {
        (Text(label + " ").foregroundStyle(.secondary)
            + Text("\(Int(percent))%").foregroundStyle(color(for: percent)))
            .font(Theme.Font.caption.monospacedDigit())
    }

    private func tempText(_ label: String, _ celsius: Double,
                          _ limit: (warning: Double, critical: Double)) -> some View {
        (Text(label + " ").foregroundStyle(.secondary)
            + Text("\(Int(celsius.rounded()))°").foregroundStyle(tempColor(celsius, limit)))
            .font(Theme.Font.caption.monospacedDigit())
    }

    private func tempColor(_ celsius: Double, _ limit: (warning: Double, critical: Double)) -> Color {
        switch SystemMetrics.level(celsius, limit) {
        case .warning: .orange
        case .critical: .red
        default: .secondary
        }
    }

    private func color(for percent: Double) -> Color {
        switch percent {
        case ..<75: .secondary
        case ..<90: .orange
        default: .red
        }
    }
}
