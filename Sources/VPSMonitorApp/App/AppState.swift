import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var snapshots: [ServerSnapshot] = []
    @Published private(set) var servers: [Server] = []
    @Published var selectedServerID: UUID?

    /// True while showing the built-in demo servers (nothing configured yet).
    @Published private(set) var isDemoMode: Bool = false

    /// Start the app automatically at login. Mirrors SMAppService registration.
    @Published var launchAtLogin: Bool = LoginItemService.isEnabled {
        didSet { LoginItemService.setEnabled(launchAtLogin) }
    }

    /// Set by the AppKit layer (AppDelegate) so SwiftUI rows can trigger windows
    /// without depending on the SwiftUI `openWindow` environment.
    var onOpenDashboard: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    func requestOpenDashboard(serverID: UUID? = nil) {
        if let serverID { selectedServerID = serverID }
        onOpenDashboard?()
    }

    func requestOpenSettings() { onOpenSettings?() }

    private let cache = MetricsCache()
    private let notifications = NotificationService()
    private let store = ServerStore()
    let credentials = CredentialStore()
    private var collector: MetricsCollector!
    private var scheduler: RefreshScheduler!
    private var observationTask: Task<Void, Never>?

    var overallHealth: HealthLevel {
        snapshots.map(\.health).aggregated()
    }

    init() {
        loadServers()

        collector = MetricsCollector(
            cache: cache,
            resolveProvider: { [credentials] server in
                switch server.providerConfig.kind {
                case .mock: return MockProvider()
                case .agentHTTP: return AgentHTTPProvider(credentialStore: credentials)
                case .sshExec: return SSHExecProvider(credentialStore: credentials)
                }
            },
            endpointProvider: URLSessionEndpointProvider(),
            notifications: notifications
        )

        scheduler = RefreshScheduler { [weak self] in
            guard let self else { return }
            await self.collector.refresh(servers: await self.currentServers())
        }
    }

    // MARK: Lifecycle

    func start() {
        notifications.requestAuthorizationIfNeeded()
        Task { await scheduler.start() }
        startObservingCache()
    }

    func refreshNow() async {
        await collector.refresh(servers: servers)
        await syncFromCache()
    }

    func setPopoverOpen(_ open: Bool) {
        Task { await scheduler.setPopoverOpen(open) }
        if open { Task { await refreshNow() } }
    }

    private func currentServers() -> [Server] { servers }

    // MARK: Server configuration (CRUD)

    /// Adds or updates a server, storing its token in the Keychain (never on disk).
    /// Pass `token == nil` to leave the existing secret untouched.
    func upsertServer(_ server: Server, token: String?) {
        if let token, !token.isEmpty {
            try? credentials.saveSecret(token, for: server.providerConfig.credentialKey)
        }
        var list = isDemoMode ? [] : servers
        if let idx = list.firstIndex(where: { $0.id == server.id }) {
            list[idx] = server
        } else {
            list.append(server)
        }
        persist(list)
    }

    func deleteServer(_ id: UUID) {
        guard let server = servers.first(where: { $0.id == id }) else { return }
        try? credentials.deleteSecret(for: server.providerConfig.credentialKey)
        persist(servers.filter { $0.id != id })
    }

    private func persist(_ list: [Server]) {
        store.save(list)
        loadServers()
        let ids = Set(servers.map(\.id))
        Task {
            await cache.retain(ids)
            await refreshNow()
        }
    }

    private func loadServers() {
        let stored = store.load()
        if stored.isEmpty {
            servers = AppState.demoServers()
            isDemoMode = true
        } else {
            servers = stored
            isDemoMode = false
        }
    }

    // MARK: Cache mirroring

    private func startObservingCache() {
        guard observationTask == nil else { return }
        observationTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                await self.syncFromCache()
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    private func syncFromCache() async {
        let all = await cache.allSnapshots()
        let order = servers.map(\.id)
        let configured = Set(order)
        // Only surface snapshots for currently-configured servers — stale demo
        // snapshots may still linger in the cache between prunes.
        snapshots = all
            .filter { configured.contains($0.server.id) }
            .sorted {
                (order.firstIndex(of: $0.server.id) ?? .max) < (order.firstIndex(of: $1.server.id) ?? .max)
            }
        if selectedServerID == nil || !configured.contains(selectedServerID!) {
            selectedServerID = snapshots.first?.server.id
        }
    }

    private static func demoServers() -> [Server] {
        [
            Server(name: "VPS 01 (démo)", host: "vps01.example.com", providerConfig: ProviderConfig(kind: .mock, credentialKey: "")),
            Server(name: "VPS 02 (démo)", host: "vps02.example.com", providerConfig: ProviderConfig(kind: .mock, credentialKey: "")),
            Server(name: "VPS 03 (démo)", host: "vps03.example.com", providerConfig: ProviderConfig(kind: .mock, credentialKey: "")),
        ]
    }
}
