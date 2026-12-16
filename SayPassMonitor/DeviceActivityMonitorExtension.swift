import DeviceActivity
import Foundation
import ManagedSettings

/// Background DeviceActivityMonitor extension that automatically engages SayPass's
/// morning shield at the user's scheduled reset hour unless today is already unlocked.
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        if activity == .saypassMorningLock {
            SayPassShieldStateStore.applyMorningShieldIfNeeded()
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity == .saypassMorningLock {
            // Next day's morning interval immediately re-engages if not unlocked.
            SayPassShieldStateStore.clearShield()
        }
    }
}
