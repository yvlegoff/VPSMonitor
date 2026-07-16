import Foundation

/// Abstraction over "how do I check an HTTP endpoint / a TLS cert from the client itself".
/// This side never needs credentials for the remote server — plain client-side checks.
protocol EndpointMonitorProvider: Sendable {
    func check(_ endpoint: HTTPEndpoint) async -> HTTPEndpoint
    func checkCertificate(host: String) async -> SSLCertificate?
}
