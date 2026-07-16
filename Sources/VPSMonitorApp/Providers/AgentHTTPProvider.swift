import Foundation

/// MVP system-metrics provider: GETs a JSON snapshot from a small exporter
/// running on the VPS (e.g. a one-file agent behind a reverse proxy),
/// authenticated with a bearer token pulled from Keychain. No SSH key ever
/// touches this app.
struct AgentHTTPProvider: SystemMetricsProvider {
    private let session: URLSession
    private let credentialStore: CredentialStore

    init(session: URLSession = .shared, credentialStore: CredentialStore) {
        self.session = session
        self.credentialStore = credentialStore
    }

    func fetchPayload(for server: Server) async throws -> ProviderPayload {
        guard let endpoint = server.providerConfig.endpoint else {
            throw ProviderError.decodingFailed
        }
        var request = URLRequest(url: endpoint, timeoutInterval: 6)
        if let token = try? credentialStore.readSecret(for: server.providerConfig.credentialKey) {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ProviderError.unreachable(underlying: error)
        }

        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 { throw ProviderError.unauthorized }
            guard (200...299).contains(http.statusCode) else { throw ProviderError.decodingFailed }
        }

        do {
            let dto = try JSONDecoder().decode(AgentSnapshotDTO.self, from: data)
            return dto.toPayload()
        } catch {
            throw ProviderError.decodingFailed
        }
    }
}
