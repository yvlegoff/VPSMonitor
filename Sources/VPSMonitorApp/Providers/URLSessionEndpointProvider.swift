import Foundation

/// MVP client-side endpoint checker — plain URLSession HEAD/GET + TLS trust inspection.
struct URLSessionEndpointProvider: EndpointMonitorProvider {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func check(_ endpoint: HTTPEndpoint) async -> HTTPEndpoint {
        var result = endpoint
        let start = Date()
        var request = URLRequest(url: endpoint.url, timeoutInterval: 8)
        request.httpMethod = "GET"
        do {
            let (_, response) = try await session.data(for: request)
            let elapsedMS = Date().timeIntervalSince(start) * 1000
            result.lastResponseTimeMS = elapsedMS
            result.lastStatusCode = (response as? HTTPURLResponse)?.statusCode
        } catch {
            result.lastStatusCode = nil
            result.lastResponseTimeMS = nil
        }
        result.lastCheckedAt = .now
        return result
    }

    func checkCertificate(host: String) async -> SSLCertificate? {
        // Placeholder: full implementation inspects SecTrust from the TLS handshake
        // via a URLSessionDelegate. Stubbed for MVP skeleton — wire up in V2.
        nil
    }
}
