import Foundation

/// Which provider backs a server and how to reach it. Never carries the secret
/// itself — only a Keychain reference. See CredentialStore.
enum ProviderKind: String, Codable, CaseIterable {
    case agentHTTP   // MVP: lightweight JSON exporter over HTTPS
    case sshExec     // V2: command execution over SSH
    case mock        // dev/previews
}

struct ProviderConfig: Codable, Equatable {
    var kind: ProviderKind
    var endpoint: URL?          // agentHTTP base URL
    var sshHost: String?        // sshExec
    var sshPort: Int = 22
    var sshUser: String?
    var credentialKey: String   // Keychain account identifier, never the secret
}
