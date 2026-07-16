import SwiftUI

struct EventsTimelineView: View {
    let events: [InfraEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Événements récents").font(Theme.Font.title)
            if events.isEmpty {
                Text("Aucun événement récent").font(Theme.Font.caption).foregroundStyle(.secondary)
            }
            ForEach(events.sorted(by: { $0.date > $1.date })) { event in
                HStack(alignment: .top) {
                    StatusDot(level: event.level, size: 6)
                        .padding(.top, 4)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(event.message).font(Theme.Font.label)
                        Text("\(event.source) · \(event.date.formatted(.relative(presentation: .named)))")
                            .font(Theme.Font.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .cardStyle()
    }
}
