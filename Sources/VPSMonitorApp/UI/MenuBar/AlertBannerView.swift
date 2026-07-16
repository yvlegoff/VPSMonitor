import SwiftUI

struct AlertBannerView: View {
    let snapshot: ServerSnapshot

    private var criticalMessage: String? {
        if snapshot.lastError != nil { return "\(snapshot.server.name) injoignable" }
        if let metrics = snapshot.metrics, metrics.health == .critical {
            return "\(snapshot.server.name): charge système critique"
        }
        return nil
    }

    var body: some View {
        if let message = criticalMessage {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(message)
                    .font(Theme.Font.label)
                Spacer()
            }
            .padding(Theme.Spacing.sm)
            .background(Color.red.opacity(0.15), in: RoundedRectangle(cornerRadius: Theme.Radius.row))
        }
    }
}
