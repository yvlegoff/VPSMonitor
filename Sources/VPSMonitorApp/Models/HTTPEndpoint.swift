import Foundation

struct HTTPEndpoint: Codable, Identifiable, Equatable {
    let id: UUID
    var url: URL
    var label: String
    var lastStatusCode: Int?
    var lastResponseTimeMS: Double?
    var lastCheckedAt: Date?
    var expectedStatusCodes: Set<Int> = [200]

    init(id: UUID = UUID(), url: URL, label: String, lastStatusCode: Int? = nil, lastResponseTimeMS: Double? = nil, lastCheckedAt: Date? = nil) {
        self.id = id
        self.url = url
        self.label = label
        self.lastStatusCode = lastStatusCode
        self.lastResponseTimeMS = lastResponseTimeMS
        self.lastCheckedAt = lastCheckedAt
    }

    var health: HealthLevel {
        guard let code = lastStatusCode else { return .unreachable }
        if !expectedStatusCodes.contains(code) { return .critical }
        if let ms = lastResponseTimeMS, ms > 1500 { return .warning }
        return .healthy
    }
}
