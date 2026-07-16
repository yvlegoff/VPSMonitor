import Foundation

struct ScheduledJob: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var schedule: String        // cron expression or human label
    var lastRunAt: Date?
    var lastRunSucceeded: Bool?
    var nextRunAt: Date?

    init(id: UUID = UUID(), name: String, schedule: String, lastRunAt: Date? = nil, lastRunSucceeded: Bool? = nil, nextRunAt: Date? = nil) {
        self.id = id
        self.name = name
        self.schedule = schedule
        self.lastRunAt = lastRunAt
        self.lastRunSucceeded = lastRunSucceeded
        self.nextRunAt = nextRunAt
    }

    var health: HealthLevel {
        guard let succeeded = lastRunSucceeded else { return .loading }
        return succeeded ? .healthy : .critical
    }
}
