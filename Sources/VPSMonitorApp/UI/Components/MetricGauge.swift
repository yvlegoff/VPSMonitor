import SwiftUI

/// Compact "label + percent" readout used in dense rows (CPU 66%, RAM 22%...).
struct MetricGauge: View {
    let label: String
    let percent: Double

    private var color: Color {
        switch percent {
        case ..<75: .green
        case ..<90: .yellow
        default: .red
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            Text(label)
                .font(Theme.Font.caption)
                .foregroundStyle(.secondary)
            Text("\(Int(percent))%")
                .font(Theme.Font.metric)
                .foregroundStyle(color)
        }
    }
}
