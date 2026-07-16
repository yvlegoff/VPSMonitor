import SwiftUI

struct DashboardSidebar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        List(appState.snapshots, selection: $appState.selectedServerID) { snapshot in
            HStack {
                StatusDot(level: snapshot.health)
                VStack(alignment: .leading) {
                    Text(snapshot.server.name).font(Theme.Font.label)
                    Text(snapshot.server.host).font(Theme.Font.caption).foregroundStyle(.secondary)
                }
            }
            .tag(snapshot.server.id)
        }
        .navigationTitle("Infrastructure")
    }
}
