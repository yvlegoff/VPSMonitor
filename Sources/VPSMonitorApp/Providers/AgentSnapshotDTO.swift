import Foundation

/// Wire format shared by every system-metrics transport (HTTP agent, SSH one-shot).
/// Keep this flat and stable — it's the contract between the app and whatever
/// runs on the VPS.
struct AgentSnapshotDTO: Decodable {
    struct Load: Decodable { let one: Double; let five: Double; let fifteen: Double }
    struct Service: Decodable { let name: String; let running: Bool; let detail: String?; let restarts: Int? }
    struct Container: Decodable { let name: String; let image: String; let state: String; let cpuPercent: Double?; let ramMB: Double? }
    struct Job: Decodable { let name: String; let schedule: String; let lastRunSucceeded: Bool?; let lastRunAt: Date? }
    struct Cert: Decodable { let host: String; let expiresAt: String; let issuer: String? }

    let cpuPercent: Double
    let ramUsedPercent: Double
    let diskUsedPercent: Double
    let swapUsedPercent: Double
    let cpuTempCelsius: Double?
    let nvmeTempCelsius: Double?
    let load: Load
    let uptimeSeconds: Double
    let services: [Service]
    let containers: [Container]
    let jobs: [Job]
    let certificates: [Cert]?
    let recentErrors5xx: Int?
    let backupAgeSeconds: Double?
    let certbotTimerActive: Bool?

    func toPayload() -> ProviderPayload {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let certs: [SSLCertificate] = (certificates ?? []).compactMap { c in
            guard let date = iso.date(from: c.expiresAt) else { return nil }
            return SSLCertificate(host: c.host, expiresAt: date, issuer: c.issuer)
        }
        return ProviderPayload(
            metrics: SystemMetrics(
                cpuPercent: cpuPercent,
                ramUsedPercent: ramUsedPercent,
                diskUsedPercent: diskUsedPercent,
                swapUsedPercent: swapUsedPercent,
                cpuTempCelsius: cpuTempCelsius,
                nvmeTempCelsius: nvmeTempCelsius,
                loadAverage: LoadAverage(one: load.one, five: load.five, fifteen: load.fifteen),
                uptimeSeconds: uptimeSeconds,
                sampledAt: .now
            ),
            services: services.map { ServiceStatus(name: $0.name, isRunning: $0.running, detail: $0.detail, restarts: $0.restarts ?? 0) },
            containers: containers.map { DockerContainer(name: $0.name, image: $0.image, state: $0.state, cpuPercent: $0.cpuPercent, ramMB: $0.ramMB) },
            jobs: jobs.map { ScheduledJob(name: $0.name, schedule: $0.schedule, lastRunAt: $0.lastRunAt, lastRunSucceeded: $0.lastRunSucceeded) },
            certificates: certs,
            recentErrors5xx: recentErrors5xx,
            backupAgeSeconds: backupAgeSeconds,
            certbotTimerActive: certbotTimerActive
        )
    }
}
