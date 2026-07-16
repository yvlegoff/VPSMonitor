import SwiftUI
import AppKit

/// Makes the hosting MenuBarExtra window transparent AND rounds the system
/// NSVisualEffectView that sits behind our content — that square effect view is
/// the leftover boxed frame around the rounded panel. Keeps the drop shadow.
struct TransparentWindow: NSViewRepresentable {
    var cornerRadius: CGFloat = Theme.Radius.panel

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(from: view) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(from: nsView) }
    }

    private func apply(from view: NSView) {
        guard let window = view.window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true

        guard let content = window.contentView else { return }
        // Round the contentView layer itself: this clips EVERYTHING inside the
        // window (including any square system NSVisualEffectView) to the rounded
        // shape, which is what finally kills the boxed corners.
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor.clear.cgColor
        content.layer?.cornerRadius = cornerRadius
        content.layer?.cornerCurve = .continuous
        content.layer?.masksToBounds = true

        for candidate in allSubviews(of: content) {
            guard let effect = candidate as? NSVisualEffectView else { continue }
            effect.wantsLayer = true
            effect.layer?.cornerRadius = cornerRadius
            effect.layer?.cornerCurve = .continuous
            effect.layer?.masksToBounds = true
        }
    }

    private func allSubviews(of view: NSView) -> [NSView] {
        view.subviews + view.subviews.flatMap(allSubviews(of:))
    }
}
