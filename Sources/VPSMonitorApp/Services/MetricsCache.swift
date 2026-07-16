import Foundation

/// Holds the last known snapshot per server plus short in-memory history for
/// sparklines. Actor-isolated so collector writes and UI reads never race.
actor MetricsCache {
    private var snapshots: [UUID: ServerSnapshot] = [:]

    func snapshot(for id: UUID) -> ServerSnapshot? {
        snapshots[id]
    }

    func allSnapshots() -> [ServerSnapshot] {
        Array(snapshots.values)
    }

    func seed(_ servers: [Server]) {
        for server in servers where snapshots[server.id] == nil {
            snapshots[server.id] = ServerSnapshot(server: server)
        }
    }

    /// Drops cached snapshots for servers that are no longer configured (e.g.
    /// demo servers after the first real one is added).
    func retain(_ ids: Set<UUID>) {
        snapshots = snapshots.filter { ids.contains($0.key) }
    }

    /// Requires `seed(_:)` to have registered the server first — silently
    /// no-ops otherwise rather than fabricating a placeholder server.
    func applySuccess(serverID: UUID, payload: ProviderPayload) {
        guard var snap = snapshots[serverID] else { return }
        snap.metrics = payload.metrics
        // Crash-loop detection: flag services whose NRestarts grew since the
        // previous poll. Compare by name — ServiceStatus ids are per-payload.
        let previousRestarts = Dictionary(
            snap.services.map { ($0.name, $0.restarts) },
            uniquingKeysWith: { first, _ in first }
        )
        snap.services = payload.services.map { service in
            var service = service
            if let previous = previousRestarts[service.name], service.restarts > previous {
                service.restartsIncreased = true
            }
            return service
        }
        snap.containers = payload.containers
        snap.jobs = payload.jobs
        snap.certificates = payload.certificates
        snap.recentErrors5xx = payload.recentErrors5xx
        snap.backupAgeSeconds = payload.backupAgeSeconds
        snap.certbotTimerActive = payload.certbotTimerActive
        snap.lastError = nil
        snap.lastUpdatedAt = .now
        snap.cpuHistory.append(payload.metrics.cpuPercent)
        snap.diskHistory.append(payload.metrics.diskUsedPercent)
        snapshots[serverID] = snap
    }

    func applyFailure(serverID: UUID, error: Error) {
        guard var snap = snapshots[serverID] else { return }
        snap.lastError = error.localizedDescription
        snapshots[serverID] = snap
    }

    func applyEndpoints(serverID: UUID, endpoints: [HTTPEndpoint]) {
        guard var snap = snapshots[serverID] else { return }
        snap.endpoints = endpoints
        snapshots[serverID] = snap
    }

    func applyCertificates(serverID: UUID, certificates: [SSLCertificate]) {
        guard var snap = snapshots[serverID] else { return }
        snap.certificates = certificates
        snapshots[serverID] = snap
    }
}
