import Foundation

struct ServiceStatus: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String          // "nginx", "docker", "postgresql"...
    var isRunning: Bool
    var detail: String?       // e.g. "2 redémarrage(s)"
    var restarts: Int         // NRestarts — a growing count signals a crash loop
    /// Set by MetricsCache when NRestarts grew since the previous poll — the
    /// crash-loop signal. A historical nonzero count alone is not an alert
    /// (the service may have restarted once weeks ago and been fine since).
    var restartsIncreased: Bool

    init(id: UUID = UUID(), name: String, isRunning: Bool, detail: String? = nil,
         restarts: Int = 0, restartsIncreased: Bool = false) {
        self.id = id
        self.name = name
        self.isRunning = isRunning
        self.detail = detail
        self.restarts = restarts
        self.restartsIncreased = restartsIncreased
    }

    /// Down = critical. Running but restart count just grew = warning (a crash
    /// loop is "active" at the instant of every check yet effectively broken).
    var health: HealthLevel {
        if !isRunning { return .critical }
        return restartsIncreased ? .warning : .healthy
    }
}
