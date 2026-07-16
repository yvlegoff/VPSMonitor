import SwiftUI

struct DashboardWindow: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationSplitView {
            DashboardSidebar()
        } detail: {
            if let id = appState.selectedServerID,
               let snapshot = appState.snapshots.first(where: { $0.server.id == id }) {
                ServerDetailView(snapshot: snapshot)
            } else if let first = appState.snapshots.first {
                ServerDetailView(snapshot: first)
            } else {
                ContentUnavailableView("Aucun serveur", systemImage: "server.rack")
            }
        }
        .frame(minWidth: 760, minHeight: 480)
    }
}
