import SwiftUI

@main
struct VPSMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The menu bar item, popover panel, and dashboard window are all managed
        // imperatively by AppDelegate (custom NSStatusItem + NSPanel) so we get
        // clean rounded corners. This empty Settings scene just satisfies the
        // App protocol without creating a stray window.
        Settings {
            EmptyView()
        }
    }
}
