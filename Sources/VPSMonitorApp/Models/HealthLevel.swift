import SwiftUI

/// Ordered by severity — aggregation always takes the max.
enum HealthLevel: Int, Comparable, Codable, CaseIterable {
    case loading
    case healthy
    case warning
    case critical
    case unreachable

    static func < (lhs: HealthLevel, rhs: HealthLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var label: String {
        switch self {
        case .loading: "Chargement"
        case .healthy: "OK"
        case .warning: "Attention"
        case .critical: "Critique"
        case .unreachable: "Injoignable"
        }
    }

    var color: Color {
        switch self {
        case .loading: .secondary
        case .healthy: .green
        case .warning: .orange
        case .critical: .red
        case .unreachable: .gray
        }
    }

    var systemImage: String {
        switch self {
        case .loading: "circle.dotted"
        case .healthy: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .critical: "xmark.octagon.fill"
        case .unreachable: "bolt.slash.fill"
        }
    }
}

extension Sequence where Element == HealthLevel {
    /// Aggregation rule used everywhere: overall status is the worst of its parts.
    func aggregated() -> HealthLevel {
        self.max() ?? .loading
    }
}
