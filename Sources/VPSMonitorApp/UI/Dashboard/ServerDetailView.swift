import SwiftUI

struct ServerDetailView: View {
    let snapshot: ServerSnapshot

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                HStack {
                    StatusDot(level: snapshot.health, size: 12)
                    Text(snapshot.server.name).font(.system(size: 20, weight: .bold))
                    Text(snapshot.server.host).font(Theme.Font.caption).foregroundStyle(.secondary)
                    Spacer()
                }

                if let metrics = snapshot.metrics {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Theme.Spacing.md)], spacing: Theme.Spacing.md) {
                        metricCard("CPU", metrics.cpuPercent)
                        metricCard("RAM", metrics.ramUsedPercent)
                        metricCard("Disque", metrics.diskUsedPercent)
                        metricCard("Swap", metrics.swapUsedPercent)
                        // Bare metal only — a VM has no sensor to report.
                        if let temp = metrics.cpuTempCelsius {
                            temperatureCard("Temp. CPU", temp, SystemMetrics.TempLimit.cpu)
                        }
                        if let temp = metrics.nvmeTempCelsius {
                            temperatureCard("Temp. NVMe", temp, SystemMetrics.TempLimit.nvme)
                        }
                    }

                    HStack(spacing: Theme.Spacing.lg) {
                        Text("Load: \(metrics.loadAverage.one, specifier: "%.2f") / \(metrics.loadAverage.five, specifier: "%.2f") / \(metrics.loadAverage.fifteen, specifier: "%.2f")")
                        Text("Uptime: \(formattedUptime(metrics.uptimeSeconds))")
                    }
                    .font(Theme.Font.caption)
                    .foregroundStyle(.secondary)
                }

                if !snapshot.services.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Services").font(Theme.Font.title)
                        ForEach(snapshot.services) { ServiceToggleRow(service: $0) }
                    }
                    .cardStyle()
                }

                if !snapshot.containers.isEmpty {
                    ContainersSection(containers: snapshot.containers)
                }

                if !snapshot.endpoints.isEmpty || !snapshot.certificates.isEmpty {
                    EndpointsSection(endpoints: snapshot.endpoints, certificates: snapshot.certificates)
                }

                EventsTimelineView(events: [])
            }
            .padding(Theme.Spacing.lg)
        }
    }

    private func metricCard(_ label: String, _ percent: Double) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(label.uppercased()).font(Theme.Font.caption).foregroundStyle(.secondary)
            Text("\(Int(percent))%").font(.system(size: 22, weight: .bold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func temperatureCard(_ label: String, _ celsius: Double, _ limit: (warning: Double, critical: Double)) -> some View {
        let color: Color = switch SystemMetrics.level(celsius, limit) {
        case .warning: .yellow
        case .critical: .red
        default: .primary
        }
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(label.uppercased()).font(Theme.Font.caption).foregroundStyle(.secondary)
            Text("\(Int(celsius.rounded()))°C")
                .font(.system(size: 22, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func formattedUptime(_ seconds: TimeInterval) -> String {
        let days = Int(seconds) / 86400
        let hours = (Int(seconds) % 86400) / 3600
        return "\(days)j \(hours)h"
    }
}
