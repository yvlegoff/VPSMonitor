import Foundation

/// Orchestrates one polling pass: fans out to providers per server in
/// parallel, writes results into the cache, never lets one server's failure
/// affect another (degraded mode is per-server, not global).
actor MetricsCollector {
    private let cache: MetricsCache
    /// Resolves the right provider per server (agent HTTP, SSH, mock…) from its
    /// providerConfig.kind — lets one collector drive a mix of real and demo servers.
    private let resolveProvider: @Sendable (Server) -> SystemMetricsProvider
    private let endpointProvider: EndpointMonitorProvider
    private let notifications: NotificationService

    init(cache: MetricsCache,
         resolveProvider: @escaping @Sendable (Server) -> SystemMetricsProvider,
         endpointProvider: EndpointMonitorProvider,
         notifications: NotificationService) {
        self.cache = cache
        self.resolveProvider = resolveProvider
        self.endpointProvider = endpointProvider
        self.notifications = notifications
    }

    func refresh(servers: [Server], endpointsByServer: [UUID: [HTTPEndpoint]] = [:]) async {
        await cache.seed(servers)

        await withTaskGroup(of: Void.self) { group in
            for server in servers {
                group.addTask { [self] in
                    await self.refreshOne(server)
                }
                if let endpoints = endpointsByServer[server.id] {
                    for endpoint in endpoints {
                        group.addTask { [self] in
                            await self.refreshEndpoint(serverID: server.id, endpoint: endpoint)
                        }
                    }
                }
            }
        }
    }

    private func refreshOne(_ server: Server) async {
        do {
            let provider = resolveProvider(server)
            let payload = try await withTimeout(seconds: 6) {
                try await provider.fetchPayload(for: server)
            }
            await cache.applySuccess(serverID: server.id, payload: payload)
            // Notify on the aggregated snapshot health, not just raw metrics —
            // a dead service or stale backup should fire a notification too.
            let aggregated = await cache.snapshot(for: server.id)?.health ?? payload.metrics.health
            notifications.notifyIfTransitioned(key: "\(server.id)-system", serverName: server.name, componentName: "Système", newLevel: aggregated)
        } catch {
            await cache.applyFailure(serverID: server.id, error: error)
            notifications.notifyIfTransitioned(key: "\(server.id)-system", serverName: server.name, componentName: "Système", newLevel: .unreachable)
        }
    }

    private func refreshEndpoint(serverID: UUID, endpoint: HTTPEndpoint) async {
        let checked = await endpointProvider.check(endpoint)
        var current = await cache.snapshot(for: serverID)?.endpoints ?? []
        current.removeAll { $0.id == checked.id }
        current.append(checked)
        await cache.applyEndpoints(serverID: serverID, endpoints: current)
        notifications.notifyIfTransitioned(key: "\(serverID)-\(checked.id)", serverName: "", componentName: checked.label, newLevel: checked.health)
    }
}

struct TimeoutError: Error, LocalizedError {
    var errorDescription: String? { "Délai dépassé" }
}

func withTimeout<T: Sendable>(seconds: Double, operation: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            throw TimeoutError()
        }
        let result = try await group.next()!
        group.cancelAll()
        return result
    }
}
