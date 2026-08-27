import AppKit
import SwiftUI
import Combine

/// Borderless panels can't become key by default, which would break SwiftUI
/// buttons, hover, and scrolling inside the popover. Force it.
final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Fully custom menu-bar controller — NSStatusItem + a borderless transparent
/// panel hosting the SwiftUI popover. This is what apps like BetterDisplay do,
/// and it's the only way to get truly clean rounded corners (MenuBarExtra's
/// system window always leaves a boxed frame).
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let appState = AppState()
    private var statusItem: NSStatusItem!
    private var panel: NSPanel!
    private var panelHosting: NSHostingController<AnyView>!
    private var dashboardWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var eventMonitor: Any?
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Writing to a broken pipe (e.g. an SSH stdin the remote never reads)
        // otherwise raises SIGPIPE and kills the app; ignore it process-wide.
        signal(SIGPIPE, SIG_IGN)

        appState.onOpenDashboard = { [weak self] in self?.openDashboard() }
        appState.onOpenSettings = { [weak self] in self?.openSettings() }
        appState.start()

        setupStatusItem()
        setupPanel()

        // Recolor the menu-bar glyph whenever overall health changes.
        appState.$snapshots
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusIcon() }
            .store(in: &cancellables)
        updateStatusIcon()

        // A panel hides itself when the app deactivates (Cmd-Tab, Mission
        // Control…) without going through closePanel(). Route that through the
        // single teardown path, otherwise the scheduler would stay stuck in its
        // fast cadence and the click monitor would leak.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidResignActive),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )

        closeStraySwiftUIWindow()
    }

    @objc private func appDidResignActive() {
        if panel.isVisible { closePanel() }
    }

    /// SwiftUI's `Settings` scene (kept only so `App.body` has a valid Scene —
    /// the real popover/dashboard/settings windows are all AppKit-managed) can
    /// auto-open an empty "VPSMonitor Settings" window on launch, especially
    /// when started as a login item. Close it if it appears; it's never ours.
    ///
    /// Careful with the filter: NSApp.windows also contains the status bar
    /// item's own NSStatusBarWindow — closing that one leaves the icon drawn
    /// but with button.window == nil, which silently kills the click handler.
    private func closeStraySwiftUIWindow() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for window in NSApp.windows {
                if window === self.panel { continue }
                let className = String(describing: type(of: window))
                if className.contains("StatusBar") || window === self.statusItem.button?.window { continue }
                window.close()
            }
        }
    }

    // MARK: Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(togglePanel)
            button.target = self
        }
    }

    private func updateStatusIcon() {
        guard let button = statusItem.button else { return }
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        let image = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "État infra")?
            .withSymbolConfiguration(config)
        button.image = image
        button.contentTintColor = NSColor(appState.overallHealth.color)
    }

    // MARK: Panel

    private func setupPanel() {
        let hosting = NSHostingController(rootView: AnyView(PopoverRootView().environmentObject(appState)))
        hosting.sizingOptions = [.preferredContentSize]
        self.panelHosting = hosting

        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: Theme.Layout.popoverWidth, height: 400),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = hosting
        panel.isMovable = false
        self.panel = panel
    }

    @objc private func togglePanel() {
        if panel.isVisible {
            closePanel()
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }

        // Force layout so the SwiftUI content reports a real size before we place it.
        panelHosting.view.layoutSubtreeIfNeeded()
        let size = panelHosting.view.fittingSize
        if size.width > 1, size.height > 1 {
            panel.setContentSize(size)
        }

        let buttonRect = button.convert(button.bounds, to: nil)
        let screenRect = buttonWindow.convertToScreen(buttonRect)
        let panelWidth = panel.frame.width
        var origin = NSPoint(
            x: screenRect.midX - panelWidth / 2,
            y: screenRect.minY - panel.frame.height - 6
        )
        // Keep on-screen horizontally.
        if let screen = buttonWindow.screen {
            let maxX = screen.visibleFrame.maxX - panelWidth - 8
            origin.x = min(max(screen.visibleFrame.minX + 8, origin.x), maxX)
        }
        panel.setFrameOrigin(origin)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // Switches the scheduler to its fast cadence and refreshes right away.
        appState.setPopoverOpen(true)

        // Dismiss when clicking outside the panel.
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePanel()
        }
    }

    private func closePanel() {
        panel.orderOut(nil)
        appState.setPopoverOpen(false)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    // MARK: Dashboard window

    private func openDashboard() {
        closePanel()
        if let window = dashboardWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: DashboardWindow().environmentObject(appState))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Dashboard"
        window.setContentSize(NSSize(width: 860, height: 560))
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        dashboardWindow = window
    }

    private func openSettings() {
        closePanel()
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: SettingsView().environmentObject(appState))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Réglages — VPSMonitor"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }
}
