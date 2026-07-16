import SwiftUI

/// Backing store for the edit form. Uses @Published fields (an ObservableObject)
/// rather than @State because the macOS 27 SDK ships @State as a macro whose
/// plugin doesn't load under CommandLineTools.
final class ServerFormModel: ObservableObject {
    @Published var id = UUID()
    @Published var name = ""
    @Published var host = ""
    @Published var kind: ProviderKind = .sshExec
    @Published var sshDest = ""
    @Published var endpoint = ""
    @Published var token = ""
    @Published var isNew = true

    func loadNew() {
        id = UUID(); name = ""; host = ""; kind = .sshExec
        sshDest = ""; endpoint = ""; token = ""; isNew = true
    }

    func load(_ server: Server) {
        id = server.id
        name = server.name
        host = server.host
        kind = server.providerConfig.kind
        sshDest = server.providerConfig.sshHost ?? ""
        endpoint = server.providerConfig.endpoint?.absoluteString ?? ""
        token = ""            // never surface stored secrets
        isNew = false
    }

    /// Builds a Server from the form, or nil if required fields are missing.
    func makeServer() -> Server? {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { return nil }
        var config = ProviderConfig(kind: kind, credentialKey: id.uuidString)
        switch kind {
        case .sshExec:
            let dest = sshDest.trimmingCharacters(in: .whitespaces)
            guard !dest.isEmpty else { return nil }
            config.sshHost = dest
        case .agentHTTP:
            guard let url = URL(string: endpoint.trimmingCharacters(in: .whitespaces)),
                  url.scheme != nil else { return nil }
            config.endpoint = url
        case .mock:
            break
        }
        return Server(id: id, name: trimmedName, host: host.trimmingCharacters(in: .whitespaces), providerConfig: config)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var form = ServerFormModel()

    var body: some View {
        HSplitView {
            serverList
                .frame(minWidth: 200, maxWidth: 260)
            editor
                .frame(minWidth: 340)
        }
        .frame(width: 640, height: 420)
    }

    // MARK: Sidebar list

    private var serverList: some View {
        VStack(spacing: 0) {
            if appState.isDemoMode {
                Text("Serveurs de démonstration.\nAjoute un serveur pour passer en réel.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
            List {
                ForEach(appState.servers) { server in
                    Button {
                        form.load(server)
                    } label: {
                        HStack {
                            Image(systemName: server.providerConfig.kind == .mock ? "cube.transparent" : "server.rack")
                            VStack(alignment: .leading) {
                                Text(server.name).font(Theme.Font.label)
                                Text(subtitle(for: server))
                                    .font(Theme.Font.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if form.id == server.id && !form.isNew {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            Divider()
            Button {
                form.loadNew()
            } label: {
                Label("Ajouter un serveur", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderless)
            .padding(8)
        }
    }

    private func subtitle(for server: Server) -> String {
        switch server.providerConfig.kind {
        case .sshExec: return server.providerConfig.sshHost ?? "SSH"
        case .agentHTTP: return server.providerConfig.endpoint?.host ?? "Agent HTTP"
        case .mock: return "Démo"
        }
    }

    // MARK: Editor

    private var editor: some View {
        Form {
            Section("Général") {
                Toggle("Lancer au démarrage de macOS", isOn: $appState.launchAtLogin)
            }

            Section("Serveur") {
                TextField("Nom", text: $form.name)
                Picker("Source", selection: $form.kind) {
                    Text("SSH (recommandé)").tag(ProviderKind.sshExec)
                    Text("Agent HTTP").tag(ProviderKind.agentHTTP)
                    Text("Démo (mock)").tag(ProviderKind.mock)
                }
            }

            if form.kind == .sshExec {
                Section("Connexion SSH") {
                    TextField("Destination (user@ip ou alias ~/.ssh/config)", text: $form.sshDest)
                    Text("Rien à installer sur le serveur. Utilise ta clé SSH existante. Nécessite un accès sans mot de passe (clé).")
                        .font(Theme.Font.caption).foregroundStyle(.secondary)
                }
            }

            if form.kind == .agentHTTP {
                Section("Connexion agent") {
                    TextField("Hôte (info)", text: $form.host)
                    TextField("Endpoint (https://…/vps-metrics)", text: $form.endpoint)
                    SecureField(form.isNew ? "Token" : "Token (laisser vide = inchangé)", text: $form.token)
                    Text("Le token est stocké dans le Keychain macOS, jamais sur disque.")
                        .font(Theme.Font.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                HStack {
                    Button(form.isNew ? "Ajouter" : "Enregistrer") {
                        if let server = form.makeServer() {
                            appState.upsertServer(server, token: form.token.isEmpty ? nil : form.token)
                            form.load(server)
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(form.makeServer() == nil)

                    if !form.isNew {
                        Button("Supprimer", role: .destructive) {
                            appState.deleteServer(form.id)
                            form.loadNew()
                        }
                    }
                    Spacer()
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
