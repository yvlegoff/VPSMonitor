import SwiftUI

struct ContainersSection: View {
    let containers: [DockerContainer]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Conteneurs Docker").font(Theme.Font.title)
            ForEach(containers) { container in
                HStack {
                    StatusDot(level: container.health)
                    Text(container.name).font(Theme.Font.label)
                    Text(container.image).font(Theme.Font.caption).foregroundStyle(.secondary)
                    Spacer()
                    if let cpu = container.cpuPercent {
                        Text("CPU \(cpu, specifier: "%.1f")%").font(Theme.Font.caption)
                    }
                    if let ram = container.ramMB {
                        Text("RAM \(Int(ram))MB").font(Theme.Font.caption)
                    }
                    Text(container.state).font(Theme.Font.caption).foregroundStyle(container.health.color)
                }
            }
        }
        .cardStyle()
    }
}
