import Foundation

struct Server: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var host: String
    var providerConfig: ProviderConfig
    var pollIntervalSeconds: TimeInterval = 30

    init(id: UUID = UUID(), name: String, host: String, providerConfig: ProviderConfig) {
        self.id = id
        self.name = name
        self.host = host
        self.providerConfig = providerConfig
    }
}

/// Everything collected for one server at a point in time. This is what the UI binds to.
struct ServerSnapshot: Codable, Identifiable, Equatable {
    var id: UUID { server.id }
    var server: Server
    var metrics: SystemMetrics?
    var services: [ServiceStatus] = []
    var containers: [DockerContainer] = []
    var endpoints: [HTTPEndpoint] = []
    var certificates: [SSLCertificate] = []
    var jobs: [ScheduledJob] = []
    var cpuHistory: MetricHistory = MetricHistory()
    var diskHistory: MetricHistory = MetricHistory()
    var recentErrors5xx: Int?
    var lastError: String?
    var lastUpdatedAt: Date?

    /// Aggregation rule: overall server health is the worst of everything it owns.
    var health: HealthLevel {
        guard lastError == nil else { return .unreachable }
        var levels: [HealthLevel] = services.map(\.health) + containers.map(\.health)
            + endpoints.map(\.health) + certificates.map(\.health) + jobs.map(\.health)
        if let metrics { levels.append(metrics.health) } else { levels.append(.loading) }
        return levels.aggregated()
    }
}
