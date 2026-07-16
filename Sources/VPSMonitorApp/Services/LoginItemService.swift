import Foundation
import ServiceManagement

/// Registers the app as a macOS login item via the modern SMAppService API
/// (macOS 13+). No helper bundle needed — the main app registers itself.
/// Works most reliably when the app lives in /Applications.
enum LoginItemService {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("VPSMonitor login item error: \(error.localizedDescription)")
        }
    }
}
