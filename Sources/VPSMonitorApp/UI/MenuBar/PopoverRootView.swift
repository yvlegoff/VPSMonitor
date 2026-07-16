import SwiftUI

struct PopoverRootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            header

            group {
                ForEach(Array(appState.snapshots.enumerated()), id: \.element.id) { index, snapshot in
                    ServerRowView(snapshot: snapshot) {
                        appState.requestOpenDashboard(serverID: snapshot.server.id)
                    }
                    if index < appState.snapshots.count - 1 { insetDivider }
                }
            }

            if let first = appState.snapshots.first {
                if !first.services.isEmpty {
                    SectionHeader(title: "SERVICES — \(first.server.name.uppercased())")
                        .padding(.bottom, -Theme.Spacing.xs)
                    group {
                        ForEach(Array(first.services.enumerated()), id: \.element.id) { index, service in
                            ServiceToggleRow(service: service)
                            if index < first.services.count - 1 { insetDivider }
                        }
                    }
                }

                let security = securityRows(first)
                if !security.isEmpty {
                    SectionHeader(title: "SÉCURITÉ")
                        .padding(.bottom, -Theme.Spacing.xs)
                    group {
                        ForEach(Array(security.enumerated()), id: \.offset) { index, row in
                            row
                            if index < security.count - 1 { insetDivider }
                        }
                    }
                }
            }

            group {
                MenuRow(action: { appState.requestOpenDashboard() }) {
                    footerRow(icon: "square.grid.2x2.fill", color: .gray, title: "Ouvrir le dashboard")
                }
                insetDivider
                MenuRow(action: { appState.requestOpenSettings() }) {
                    footerRow(icon: "gearshape.fill", color: .gray, title: "Réglages…")
                }
            }
        }
        .padding(Theme.Layout.panelPadding)
        .frame(width: Theme.Layout.popoverWidth)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .fixedSize()
    }

    // MARK: Building blocks

    /// A rounded, subtly-filled card that groups related rows (BetterDisplay-style).
    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.vertical, Theme.Spacing.xs)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
    }

    private var header: some View {
        HStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 1) {
                Text(statusTitle).font(.system(size: 15, weight: .bold))
                if let updated = appState.snapshots.compactMap(\.lastUpdatedAt).max() {
                    Text("Mis à jour \(updated.formatted(.relative(presentation: .named)))")
                        .font(Theme.Font.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            StatusDot(level: appState.overallHealth, size: 10)
            Button {
                Task { await appState.refreshNow() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.top, Theme.Spacing.xs)
    }

    private var statusTitle: String {
        switch appState.overallHealth {
        case .healthy: "Tout est opérationnel"
        case .loading: "Chargement…"
        default: appState.overallHealth.label
        }
    }

    private func certificateRow(_ cert: SSLCertificate) -> some View {
        MenuRow {
            HStack(spacing: Theme.Spacing.md) {
                StatusIconTile(systemImage: "lock.fill", color: cert.health.color)
                VStack(alignment: .leading, spacing: 1) {
                    Text(cert.host).font(Theme.Font.rowTitle)
                    Text("Certificat SSL").font(Theme.Font.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(cert.daysRemaining) j")
                    .font(Theme.Font.metric)
                    .foregroundStyle(cert.health.color)
            }
        }
    }

    /// Rows for the SÉCURITÉ card: certificates, recent 5xx, backup age, and
    /// certbot timer (the latter only when broken — a healthy timer is noise).
    private func securityRows(_ snapshot: ServerSnapshot) -> [AnyView] {
        var rows: [AnyView] = snapshot.certificates.map { AnyView(certificateRow($0)) }
        if let errors = snapshot.recentErrors5xx {
            rows.append(AnyView(errorsRow(count: errors)))
        }
        if snapshot.backupAgeSeconds != nil {
            rows.append(AnyView(backupRow(snapshot)))
        }
        if snapshot.certbotTimerActive == false {
            rows.append(AnyView(certbotRow()))
        }
        return rows
    }

    private func errorsRow(count: Int) -> some View {
        let alerting = count > ServerSnapshot.errors5xxWarningThreshold
        let color: Color = alerting ? .orange : (count == 0 ? .green : .gray)
        return MenuRow {
            HStack(spacing: Theme.Spacing.md) {
                StatusIconTile(systemImage: alerting ? "exclamationmark.bubble.fill" : "checkmark.bubble.fill", color: color)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Erreurs 5xx").font(Theme.Font.rowTitle)
                    Text("Logs nginx — 15 dernières minutes").font(Theme.Font.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(count)").font(Theme.Font.metric).foregroundStyle(alerting ? .orange : .secondary)
            }
        }
    }

    private func backupRow(_ snapshot: ServerSnapshot) -> some View {
        let stale = snapshot.isBackupStale
        let age = snapshot.backupAgeSeconds ?? 0
        return MenuRow {
            HStack(spacing: Theme.Spacing.md) {
                StatusIconTile(
                    systemImage: stale ? "externaldrive.fill.badge.xmark" : "externaldrive.fill.badge.checkmark",
                    color: stale ? .orange : .green
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text("Dernier backup").font(Theme.Font.rowTitle)
                    Text(stale ? "Le backup de la nuit a probablement raté" : "Sauvegarde quotidienne")
                        .font(Theme.Font.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(formatAge(age))
                    .font(Theme.Font.metric)
                    .foregroundStyle(stale ? .orange : .secondary)
            }
        }
    }

    private func certbotRow() -> some View {
        MenuRow {
            HStack(spacing: Theme.Spacing.md) {
                StatusIconTile(systemImage: "lock.trianglebadge.exclamationmark.fill", color: .orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Renouvellement SSL").font(Theme.Font.rowTitle)
                    Text("certbot.timer inactif — le renouvellement auto est cassé")
                        .font(Theme.Font.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("OFF")
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.18), in: Capsule())
                    .foregroundStyle(.orange)
            }
        }
    }

    private func formatAge(_ seconds: Double) -> String {
        let hours = seconds / 3600
        if hours < 1 { return "\(Int(seconds / 60)) min" }
        if hours < 48 { return "\(Int(hours)) h" }
        return "\(Int(hours / 24)) j"
    }

    private func footerRow(icon: String, color: Color, title: String) -> some View {
        HStack(spacing: Theme.Spacing.md) {
            StatusIconTile(systemImage: icon, color: color)
            Text(title).font(Theme.Font.rowTitle)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
    }

    private var insetDivider: some View {
        Divider()
            .padding(.leading, Theme.Layout.rowHPadding + 28 + Theme.Spacing.md)
    }
}
