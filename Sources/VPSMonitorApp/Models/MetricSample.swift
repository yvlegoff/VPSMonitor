import Foundation

/// One point in a sparkline history.
struct MetricSample: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let value: Double

    init(date: Date = .now, value: Double) {
        self.id = UUID()
        self.date = date
        self.value = value
    }
}

/// Fixed-capacity ring buffer backing a sparkline, kept in memory per metric.
struct MetricHistory: Codable, Equatable {
    private(set) var samples: [MetricSample] = []
    var capacity: Int = 60

    mutating func append(_ value: Double, at date: Date = .now) {
        samples.append(MetricSample(date: date, value: value))
        if samples.count > capacity {
            samples.removeFirst(samples.count - capacity)
        }
    }

    var latest: Double? { samples.last?.value }
}
