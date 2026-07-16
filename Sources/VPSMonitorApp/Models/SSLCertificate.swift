import Foundation

struct SSLCertificate: Codable, Identifiable, Equatable {
    let id: UUID
    var host: String
    var expiresAt: Date
    var issuer: String?

    init(id: UUID = UUID(), host: String, expiresAt: Date, issuer: String? = nil) {
        self.id = id
        self.host = host
        self.expiresAt = expiresAt
        self.issuer = issuer
    }

    var daysRemaining: Int {
        Calendar.current.dateComponents([.day], from: .now, to: expiresAt).day ?? 0
    }

    var health: HealthLevel {
        switch daysRemaining {
        case ..<0: .critical
        case 0..<7: .critical
        case 7..<21: .warning
        default: .healthy
        }
    }
}
