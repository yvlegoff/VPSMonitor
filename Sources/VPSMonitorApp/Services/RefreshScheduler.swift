import Foundation

/// Drives polling on a loop. The interval shrinks while the popover is open
/// (someone is watching, freshness matters) and grows while it's closed (save
/// CPU, network, and remote SSH connections).
actor RefreshScheduler {
    private var loopTask: Task<Void, Never>?
    private var isPopoverOpen = false

    var openIntervalSeconds: TimeInterval = 10
    var closedIntervalSeconds: TimeInterval = 30

    /// How long the current wait has been running. Tracked explicitly rather
    /// than as one long `Task.sleep` because the interval can change *during*
    /// the wait — see `waitForNextTick()`.
    private var waitedSeconds: TimeInterval = 0

    /// Granularity of the wait loop. One second is far below either interval,
    /// so the extra wake-ups cost nothing measurable.
    private static let sliceSeconds: TimeInterval = 1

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
                await self.waitForNextTick()
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
    }

    /// Called by the AppKit layer when the popover appears or disappears.
    /// Opening also restarts the wait: the caller refreshes immediately on
    /// open, so the next automatic tick should land one *open* interval from
    /// that moment, not from wherever the long closed interval had got to.
    func setPopoverOpen(_ open: Bool) {
        guard open != isPopoverOpen else { return }
        isPopoverOpen = open
        if open { waitedSeconds = 0 }
    }

    /// Waits out the current interval in slices, re-reading it each time. A
    /// single `Task.sleep(closedInterval)` would apply a cadence change only
    /// from the following tick — up to 30 s late, precisely when the user has
    /// just opened the popover and is looking at the numbers.
    private func waitForNextTick() async {
        waitedSeconds = 0
        while !Task.isCancelled, waitedSeconds < currentInterval() {
            try? await Task.sleep(nanoseconds: UInt64(Self.sliceSeconds * 1_000_000_000))
            waitedSeconds += Self.sliceSeconds
        }
    }

    private func currentInterval() -> TimeInterval {
        isPopoverOpen ? openIntervalSeconds : closedIntervalSeconds
    }
}
