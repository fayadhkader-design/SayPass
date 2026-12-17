import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings
import Observation

/// Manages individual-mode Apple Screen Time (`FamilyControls`, `ManagedSettings`,
/// `DeviceActivity`) morning locks, unlocks, and the weekly 10-second Emergency Bypass.
/// Opaque app tokens stay strictly on-device.
@MainActor
@Observable
public final class ShieldService {
    public private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    public private(set) var isShieldEngaged: Bool = false
    public private(set) var statusMessage: String?
    public private(set) var isScheduleActive: Bool = false

    public var config: MorningShieldConfig {
        didSet {
            SayPassShieldStateStore.saveConfig(config)
        }
    }

    public var selection: FamilyActivitySelection {
        didSet {
            SayPassShieldStateStore.saveSelection(selection)
        }
    }

    private let activityCenter = DeviceActivityCenter()

    public init() {
        self.config = SayPassShieldStateStore.loadConfig()
        self.selection = SayPassShieldStateStore.loadSelection()
        refreshState()
    }

    public var isAuthorized: Bool {
        #if TESTFLIGHT_PREVIEW
        return true
        #else
        return authorizationStatus == .approved
        #endif
    }

    public var isPreviewMode: Bool {
        #if TESTFLIGHT_PREVIEW || targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    public var selectionSummary: ShieldSelectionSummary {
        SayPassShieldStateStore.summary(for: selection)
    }

    public var effectiveShieldedCount: Int {
        if !selectionSummary.isEmpty {
            return selectionSummary.totalCount
        }
        if isPreviewMode {
            return config.simulatedBlockedAppNames.count
        }
        return 0
    }

    public var todayStatus: DailyUnlockStatus {
        let today = SayPassCalendar.isoDayString()
        let recorded = config.statusForDateISO(today)
        if recorded != .locked {
            return recorded
        }
        return isShieldEngaged || config.isMorningLockEnabled ? .locked : .unlocked
    }

    public var canUseEmergencyBypass: Bool {
        EmergencyBypassPolicy.canUseBypass(config: config)
    }

    public var remainingBypassesThisWeek: Int {
        EmergencyBypassPolicy.remainingBypassesThisWeek(config: config)
    }

    public func togglePreviewBlockedApp(_ name: String) {
        var updated = config
        if updated.simulatedBlockedAppNames.contains(name) {
            updated.simulatedBlockedAppNames.removeAll { $0 == name }
        } else {
            updated.simulatedBlockedAppNames.append(name)
        }
        config = updated
    }

    public func refreshState() {
        #if TESTFLIGHT_PREVIEW || targetEnvironment(simulator)
        authorizationStatus = .approved
        isShieldEngaged = SayPassShieldStateStore.isShieldEngaged
        isScheduleActive = config.isMorningLockEnabled
        #else
        authorizationStatus = AuthorizationCenter.shared.authorizationStatus
        isShieldEngaged = SayPassShieldStateStore.isShieldEngaged
        isScheduleActive = isAuthorized && activityCenter.activities.contains(.saypassMorningLock)
        #endif

        let today = SayPassCalendar.isoDayString()
        if config.isMorningLockEnabled && config.statusForDateISO(today) == .locked && !isShieldEngaged {
            if isPreviewMode {
                SayPassShieldStateStore.isShieldEngaged = true
                isShieldEngaged = true
            } else if isAuthorized && !selectionSummary.isEmpty {
                SayPassShieldStateStore.applyMorningShieldIfNeeded(forDateISO: today)
                isShieldEngaged = SayPassShieldStateStore.isShieldEngaged
            }
        }
    }

    public func requestAuthorization() async -> Bool {
        statusMessage = nil
        if isPreviewMode {
            statusMessage = "Preview Shield active while Screen Time entitlement review is pending."
            return true
        }
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            refreshState()
            if isAuthorized {
                statusMessage = "Screen Time connected."
                syncMorningSchedule()
            }
            return isAuthorized
        } catch {
            refreshState()
            statusMessage = "Screen Time was not granted."
            return false
        }
    }

    public func updateSelection(_ candidate: FamilyActivitySelection) {
        selection = candidate
        let summary = SayPassShieldStateStore.summary(for: candidate)
        statusMessage = summary.isEmpty
            ? "No apps selected."
            : "\(summary.displaySummary) ready for morning lock."
        syncMorningSchedule()
    }

    public func updatePromptMetadata(language: TargetLanguage, tier: FluencyTier, promptTitle: String) {
        var updated = config
        updated.targetLanguage = language
        updated.tier = tier
        updated.todayPromptTitle = promptTitle
        config = updated
    }

    public func syncMorningSchedule() {
        if isPreviewMode {
            guard config.isMorningLockEnabled else {
                SayPassShieldStateStore.isShieldEngaged = false
                isShieldEngaged = false
                isScheduleActive = false
                return
            }
            isScheduleActive = true
            let today = SayPassCalendar.isoDayString()
            if config.statusForDateISO(today) == .locked {
                SayPassShieldStateStore.isShieldEngaged = true
                isShieldEngaged = true
            }
            return
        }

        activityCenter.stopMonitoring([.saypassMorningLock])

        guard config.isMorningLockEnabled else {
            SayPassShieldStateStore.clearShield()
            isShieldEngaged = false
            isScheduleActive = false
            return
        }

        let start = DateComponents(hour: config.lockHour, minute: config.lockMinute)
        let totalStartMinutes = config.lockHour * 60 + config.lockMinute
        let endTotalMinutes = (totalStartMinutes + 23 * 60 + 58) % (24 * 60)
        let end = DateComponents(hour: endTotalMinutes / 60, minute: endTotalMinutes % 60)

        let schedule = DeviceActivitySchedule(
            intervalStart: start,
            intervalEnd: end,
            repeats: true
        )

        guard isAuthorized, !selectionSummary.isEmpty else {
            isScheduleActive = false
            return
        }
        do {
            try activityCenter.startMonitoring(.saypassMorningLock, during: schedule)
            isScheduleActive = true
            SayPassShieldStateStore.applyMorningShieldIfNeeded()
            isShieldEngaged = SayPassShieldStateStore.isShieldEngaged
        } catch {
            isScheduleActive = false
            statusMessage = "Could not schedule morning lock."
        }
    }

    public func markUnlockedForToday(date: Date = .now) {
        var updated = config
        updated.lastUnlockedDateISO = SayPassCalendar.isoDayString(for: date)
        config = updated
        if isPreviewMode {
            SayPassShieldStateStore.isShieldEngaged = false
        } else {
            SayPassShieldStateStore.clearShield()
        }
        isShieldEngaged = false
        statusMessage = "Apps unlocked for the rest of the day."
    }

    @discardableResult
    public func performEmergencyBypass(date: Date = .now) -> Bool {
        guard EmergencyBypassPolicy.canUseBypass(config: config, on: date) else {
            statusMessage = "Weekly Emergency Bypass already used."
            return false
        }
        config = EmergencyBypassPolicy.applyBypass(to: config, on: date)
        if isPreviewMode {
            SayPassShieldStateStore.isShieldEngaged = false
        } else {
            SayPassShieldStateStore.clearShield()
        }
        isShieldEngaged = false
        statusMessage = "Emergency Bypass used. Your circle has been notified."
        return true
    }

    /// Re-engages today's lock (useful during local testing and demos).
    public func relockForToday() {
        var updated = config
        updated.lastUnlockedDateISO = nil
        updated.lastBypassedDateISO = nil
        config = updated
        if isPreviewMode {
            SayPassShieldStateStore.isShieldEngaged = true
            isShieldEngaged = true
        } else if isAuthorized && !selectionSummary.isEmpty {
            SayPassShieldStateStore.applyShieldNow()
            isShieldEngaged = true
        }
        statusMessage = "Morning shield re-engaged."
    }
}
