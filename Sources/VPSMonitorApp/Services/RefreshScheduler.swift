import Foundation

/// Drives polling on a loop. Interval shrinks while the popover is open
/// (more attention, want freshness) and grows while closed (save CPU/network).
actor RefreshScheduler {
    private var loopTask: Task<Void, Never>?
    private var isPopoverOpen = false

    var openIntervalSeconds: TimeInterval = 10
    var closedIntervalSeconds: TimeInterval = 30

    private let onTick: @Sendable () async -> Void

    init(onTick: @escaping @Sendable () async -> Void) {
        self.onTick = onTick
    }

    func start() {
        guard loopTask == nil else { return }
        loopTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.onTick()
                let interval = await self.currentInterval()
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
    }

    func setPopoverOpen(_ open: Bool) {
        isPopoverOpen = open
    }

    private func currentInterval() -> TimeInterval {
        isPopoverOpen ? openIntervalSeconds : closedIntervalSeconds
    }
}
