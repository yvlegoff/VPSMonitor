import SwiftUI

/// Minimal trend line for a metric history — the compact sparkline seen
/// next to each server row.
struct SparklineView: View {
    let samples: [Double]
    var color: Color = .green
    var lineWidth: CGFloat = 1.4

    var body: some View {
        GeometryReader { geo in
            let points = normalizedPoints(in: geo.size)
            Path { path in
                guard let first = points.first else { return }
                path.move(to: first)
                for point in points.dropFirst() {
                    path.addLine(to: point)
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard samples.count > 1, let min = samples.min(), let max = samples.max() else {
            return samples.isEmpty ? [] : [CGPoint(x: 0, y: size.height / 2), CGPoint(x: size.width, y: size.height / 2)]
        }
        let range = max - min == 0 ? 1 : max - min
        let stepX = size.width / CGFloat(samples.count - 1)
        return samples.enumerated().map { index, value in
            let normalized = (value - min) / range
            let y = size.height - (CGFloat(normalized) * size.height)
            return CGPoint(x: CGFloat(index) * stepX, y: y)
        }
    }
}
