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
    var backupAgeSeconds: Double?
    var certbotTimerActive: Bool?
    var lastError: String?
    var lastUpdatedAt: Date?

    /// 5xx count in the agent's window above which we flag a warning.
    static let errors5xxWarningThreshold = 5
    /// Nightly backup runs at 02:00; older than this means last night's failed.
    static let backupMaxAgeSeconds: Double = 26 * 3600
    /// CPU is "sustained high" only if this many consecutive samples exceed 90%
    /// — a single spike (build, cron) shouldn't alert.
    static let cpuSustainedSampleCount = 3

    var isBackupStale: Bool {
        guard let backupAgeSeconds else { return false }
        return backupAgeSeconds > Self.backupMaxAgeSeconds
    }

    var isCPUSustainedHigh: Bool {
        let recent = cpuHistory.samples.suffix(Self.cpuSustainedSampleCount)
        return recent.count >= Self.cpuSustainedSampleCount && recent.allSatisfy { $0.value > 90 }
    }

    /// Aggregation rule: overall server health is the worst of everything it owns.
    var health: HealthLevel {
        guard lastError == nil else { return .unreachable }
        var levels: [HealthLevel] = services.map(\.health) + containers.map(\.health)
            + endpoints.map(\.health) + certificates.map(\.health) + jobs.map(\.health)
        if let metrics { levels.append(metrics.health) } else { levels.append(.loading) }
        if let errors = recentErrors5xx, errors > Self.errors5xxWarningThreshold { levels.append(.warning) }
        if isBackupStale { levels.append(.warning) }
        if certbotTimerActive == false { levels.append(.warning) }
        if isCPUSustainedHigh { levels.append(.warning) }
        return levels.aggregated()
    }
}
