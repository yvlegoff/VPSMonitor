import Foundation

struct LoadAverage: Codable, Equatable {
    var one: Double
    var five: Double
    var fifteen: Double
}

struct SystemMetrics: Codable, Equatable {
    var cpuPercent: Double
    var ramUsedPercent: Double
    var diskUsedPercent: Double
    var swapUsedPercent: Double
    var loadAverage: LoadAverage
    var uptimeSeconds: TimeInterval
    var sampledAt: Date

    /// Simple heuristic thresholds — tune per-server later if needed.
    var health: HealthLevel {
        let worst = max(cpuPercent, ramUsedPercent, diskUsedPercent)
        switch worst {
        case ..<75: return .healthy
        case ..<90: return .warning
        default: return .critical
        }
    }
}
