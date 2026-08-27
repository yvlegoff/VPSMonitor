import Foundation

/// Deterministic-ish fake data so the UI is fully exercisable without any
/// real infrastructure — used for dev, previews, and screenshots.
struct MockProvider: SystemMetricsProvider {
    func fetchPayload(for server: Server) async throws -> ProviderPayload {
        try? await Task.sleep(nanoseconds: 150_000_000)

        let cpu = Double.random(in: 2...70)
        let ram = Double.random(in: 15...80)
        let disk = Double.random(in: 20...90)

        return ProviderPayload(
            metrics: SystemMetrics(
                cpuPercent: cpu,
                ramUsedPercent: ram,
                diskUsedPercent: disk,
                swapUsedPercent: Double.random(in: 0...20),
                // Pretend this fake server is bare metal, so the temperature
                // cards are exercisable without one on hand.
                cpuTempCelsius: Double.random(in: 38...72),
                nvmeTempCelsius: Double.random(in: 45...78),
                loadAverage: LoadAverage(one: cpu / 25, five: cpu / 30, fifteen: cpu / 35),
                uptimeSeconds: Double.random(in: 3600...3_000_000),
                sampledAt: .now
            ),
            services: [
                ServiceStatus(name: "nginx", isRunning: true),
                ServiceStatus(name: "docker", isRunning: true),
                ServiceStatus(name: "postgres", isRunning: true),
                ServiceStatus(name: "redis", isRunning: Bool.random() || true),
            ],
            containers: [
                DockerContainer(name: "app-web", image: "app:latest", state: "running", cpuPercent: 4.2, ramMB: 210),
                DockerContainer(name: "app-worker", image: "app:latest", state: "running", cpuPercent: 1.1, ramMB: 95),
            ],
            jobs: [
                ScheduledJob(name: "backup-db", schedule: "0 3 * * *", lastRunAt: .now.addingTimeInterval(-3600), lastRunSucceeded: true),
            ]
        )
    }
}

extension EndpointMonitorProvider where Self == MockEndpointProvider {
    static var mock: MockEndpointProvider { MockEndpointProvider() }
}

struct MockEndpointProvider: EndpointMonitorProvider {
    func check(_ endpoint: HTTPEndpoint) async -> HTTPEndpoint {
        var result = endpoint
        result.lastStatusCode = 200
        result.lastResponseTimeMS = Double.random(in: 40...400)
        result.lastCheckedAt = .now
        return result
    }

    func checkCertificate(host: String) async -> SSLCertificate? {
        SSLCertificate(host: host, expiresAt: .now.addingTimeInterval(Double.random(in: 5...80) * 86400))
    }
}
