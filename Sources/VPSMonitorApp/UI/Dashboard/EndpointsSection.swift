import SwiftUI

struct EndpointsSection: View {
    let endpoints: [HTTPEndpoint]
    let certificates: [SSLCertificate]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Endpoints & SSL").font(Theme.Font.title)
            ForEach(endpoints) { endpoint in
                HStack {
                    StatusDot(level: endpoint.health)
                    Text(endpoint.label).font(Theme.Font.label)
                    Spacer()
                    if let code = endpoint.lastStatusCode {
                        Text("\(code)").font(Theme.Font.metric).foregroundStyle(endpoint.health.color)
                    }
                    if let ms = endpoint.lastResponseTimeMS {
                        Text("\(Int(ms))ms").font(Theme.Font.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if !certificates.isEmpty {
                Divider().padding(.vertical, Theme.Spacing.xs)
                ForEach(certificates) { cert in
                    HStack {
                        StatusDot(level: cert.health)
                        Text(cert.host).font(Theme.Font.label)
                        Spacer()
                        Text("\(cert.daysRemaining) j restants")
                            .font(Theme.Font.caption)
                            .foregroundStyle(cert.health.color)
                    }
                }
            }
        }
        .cardStyle()
    }
}
