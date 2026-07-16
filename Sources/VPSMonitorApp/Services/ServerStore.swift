import Foundation

/// Persists the list of configured servers as JSON in Application Support.
/// Secrets are NOT stored here — only a `credentialKey` reference; the actual
/// token lives in the Keychain (see CredentialStore).
final class ServerStore {
    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VPSMonitor", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.fileURL = base.appendingPathComponent("servers.json")
    }

    func load() -> [Server] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([Server].self, from: data)) ?? []
    }

    func save(_ servers: [Server]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(servers) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }

    var path: String { fileURL.path }
}
