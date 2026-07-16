import Foundation

/// A single fetch of everything an agent-side provider can report for one server.
struct ProviderPayload {
    var metrics: SystemMetrics
    var services: [ServiceStatus]
    var containers: [DockerContainer]
    var jobs: [ScheduledJob]
    var certificates: [SSLCertificate] = []
    var recentErrors5xx: Int? = nil
    var backupAgeSeconds: Double? = nil
    var certbotTimerActive: Bool? = nil
}

enum ProviderError: Error, LocalizedError {
    case timeout
    case unauthorized
    case decodingFailed
    case unreachable(underlying: Error)

    var errorDescription: String? {
        switch self {
        case .timeout: "Délai dépassé"
        case .unauthorized: "Authentification refusée"
        case .decodingFailed: "Réponse invalide"
        case .unreachable(let underlying): "Injoignable: \(underlying.localizedDescription)"
        }
    }
}

/// Abstraction over "how do I get system-level metrics off a server".
/// Conform to this for each transport: HTTP agent, SSH exec, Prometheus, Netdata...
protocol SystemMetricsProvider: Sendable {
    func fetchPayload(for server: Server) async throws -> ProviderPayload
}
