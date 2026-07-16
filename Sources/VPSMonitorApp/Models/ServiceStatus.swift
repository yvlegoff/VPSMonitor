import Foundation

struct ServiceStatus: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String          // "nginx", "docker", "postgresql"...
    var isRunning: Bool
    var detail: String?       // e.g. "2 redémarrage(s)"
    var restarts: Int         // NRestarts — a growing count signals a crash loop

    init(id: UUID = UUID(), name: String, isRunning: Bool, detail: String? = nil, restarts: Int = 0) {
        self.id = id
        self.name = name
        self.isRunning = isRunning
        self.detail = detail
        self.restarts = restarts
    }

    /// Down = critical. Running but with restarts = warning (possible crash loop
    /// that happens to be "up" at the instant we checked).
    var health: HealthLevel {
        if !isRunning { return .critical }
        return restarts > 0 ? .warning : .healthy
    }
}
