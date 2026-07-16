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

    /// Per-metric thresholds. Disk fills slowly and irreversibly → alert early
    /// (80%). RAM only matters when nearly exhausted (90%). CPU is deliberately
    /// absent here: an instantaneous spike (build, cron) is normal — sustained
    /// high CPU is detected at the snapshot level from history.
    var health: HealthLevel {
        let disk: HealthLevel = switch diskUsedPercent {
        case ..<80: .healthy
        case ..<90: .warning
        default: .critical
        }
        let ram: HealthLevel = switch ramUsedPercent {
        case ..<90: .healthy
        case ..<95: .warning
        default: .critical
        }
        return [disk, ram].aggregated()
    }
}
