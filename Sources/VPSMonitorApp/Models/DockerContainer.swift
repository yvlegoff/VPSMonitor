import Foundation

struct DockerContainer: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var image: String
    var state: String        // "running", "exited", "restarting"...
    var cpuPercent: Double?
    var ramMB: Double?

    init(id: UUID = UUID(), name: String, image: String, state: String, cpuPercent: Double? = nil, ramMB: Double? = nil) {
        self.id = id
        self.name = name
        self.image = image
        self.state = state
        self.cpuPercent = cpuPercent
        self.ramMB = ramMB
    }

    var health: HealthLevel {
        switch state {
        case "running": .healthy
        case "restarting": .warning
        default: .critical
        }
    }
}
