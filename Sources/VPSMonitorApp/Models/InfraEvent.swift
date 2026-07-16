import Foundation

struct InfraEvent: Codable, Identifiable, Equatable {
    let id: UUID
    var serverID: UUID
    var date: Date
    var level: HealthLevel
    var message: String
    var source: String   // "system", "docker", "endpoint", "ssl", "job"

    init(id: UUID = UUID(), serverID: UUID, date: Date = .now, level: HealthLevel, message: String, source: String) {
        self.id = id
        self.serverID = serverID
        self.date = date
        self.level = level
        self.message = message
        self.source = source
    }
}
