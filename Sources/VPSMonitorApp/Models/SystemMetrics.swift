import Foundation

struct LoadAverage: Codable, Equatable {
    var one: Double
    var five: Double
    var fifteen: Double
}

struct SystemMetrics: Codable, Equatable {
    /// Warning/critical ceilings in °C, shared by the health rollup and the UI
    /// so a gauge can never disagree with the dot next to it.
    enum TempLimit {
        /// Intel/AMD packages declare Tj max around 100 °C; throttling starts
        /// well before, and anything sustained above 80 °C means airflow.
        static let cpu = (warning: 80.0, critical: 90.0)
        /// NVMe controllers throttle at their own declared `temp1_max`, which
        /// sits around 80 °C on consumer drives.
        static let nvme = (warning: 75.0, critical: 82.0)
    }

    var cpuPercent: Double
    var ramUsedPercent: Double
    var diskUsedPercent: Double
    var swapUsedPercent: Double
    /// Only bare metal reports these: a hypervisor hides its host's sensors, so
    /// a VM always sends nil. Absent ≠ unhealthy.
    var cpuTempCelsius: Double? = nil
    var nvmeTempCelsius: Double? = nil
    var loadAverage: LoadAverage
    var uptimeSeconds: TimeInterval
    var sampledAt: Date

    /// Per-metric thresholds. Disk fills slowly and irreversibly → alert early
    /// (80%). RAM only matters when nearly exhausted (90%). CPU is deliberately
    /// absent here: an instantaneous spike (build, cron) is normal — sustained
    /// high CPU is detected at the snapshot level from history. Temperatures,
    /// unlike CPU load, are meaningful the instant they are read: a hot package
    /// is already throttling.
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
        let cpuTemp = Self.level(cpuTempCelsius, TempLimit.cpu)
        let nvmeTemp = Self.level(nvmeTempCelsius, TempLimit.nvme)
        return [disk, ram, cpuTemp, nvmeTemp].aggregated()
    }

    /// A missing sensor maps to `.healthy` — the machine isn't in trouble, it
    /// just has nothing to say.
    static func level(_ celsius: Double?, _ limit: (warning: Double, critical: Double)) -> HealthLevel {
        guard let celsius else { return .healthy }
        return switch celsius {
        case ..<limit.warning: .healthy
        case ..<limit.critical: .warning
        default: .critical
        }
    }
}
