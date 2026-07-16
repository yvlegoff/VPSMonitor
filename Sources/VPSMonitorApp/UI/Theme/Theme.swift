import SwiftUI

/// Central design tokens — macOS Control Center aesthetic: airy, translucent,
/// hover-highlighted rows, SF Symbols, quiet section headers.
enum Theme {
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
    }

    enum Radius {
        static let panel: CGFloat = 18   // outer popover, Control Center-like
        static let card: CGFloat = 12
        static let row: CGFloat = 10
    }

    enum Font {
        static let title: SwiftUI.Font = .system(size: 13, weight: .semibold)
        static let sectionHeader: SwiftUI.Font = .system(size: 11, weight: .semibold)
        static let rowTitle: SwiftUI.Font = .system(size: 13, weight: .medium)
        static let label: SwiftUI.Font = .system(size: 12, weight: .medium)
        static let caption: SwiftUI.Font = .system(size: 11, weight: .regular)
        static let metric: SwiftUI.Font = .system(size: 12, weight: .medium).monospacedDigit()
    }

    enum Layout {
        static let popoverWidth: CGFloat = 384
        static let rowMinHeight: CGFloat = 34
        static let rowHPadding: CGFloat = 10
        static let panelPadding: CGFloat = 10
    }
}

// MARK: - Control Center building blocks

/// A quiet, uppercase-ish gray section header sitting above a group of rows.
struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(Theme.Font.sectionHeader)
            .foregroundStyle(.secondary)
            .padding(.horizontal, Theme.Layout.rowHPadding + 2)
            .padding(.top, Theme.Spacing.md)
            .padding(.bottom, Theme.Spacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Tiny hover holder. Using @StateObject instead of @State because the macOS 27
/// SDK ships @State as a macro whose plugin (SwiftUIMacros) doesn't load under
/// CommandLineTools; @StateObject stays a plain property wrapper and compiles.
final class HoverState: ObservableObject {
    @Published var isHovered = false
}

/// A tappable/hoverable row with the rounded highlight behind it, exactly like
/// Control Center list rows. Content is provided by the caller.
struct MenuRow<Content: View>: View {
    var action: (() -> Void)?
    @ViewBuilder var content: () -> Content
    @StateObject private var hover = HoverState()

    var body: some View {
        Group {
            if let action {
                Button(action: action) { rowBody }
                    .buttonStyle(.plain)
            } else {
                rowBody
            }
        }
        .onHover { hover.isHovered = $0 }
    }

    private var rowBody: some View {
        content()
            .frame(minHeight: Theme.Layout.rowMinHeight)
            .padding(.horizontal, Theme.Layout.rowHPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                    .fill(Color.primary.opacity(hover.isHovered && action != nil ? 0.08 : 0))
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous))
    }
}
