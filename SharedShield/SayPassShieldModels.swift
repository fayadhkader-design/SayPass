import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// Persistent configuration shared via the App Group between the main SayPass app
/// and its Screen Time extensions (`SayPassMonitor`, `SayPassShieldConfig`, `SayPassShieldAction`).
public struct MorningShieldConfig: Codable, Hashable, Sendable {
    public var isMorningLockEnabled: Bool
    public var lockHour: Int
    public var lockMinute: Int
    public var targetLanguage: TargetLanguage
    public var tier: FluencyTier
    public var todayPromptTitle: String
    public var lastUnlockedDateISO: String?
    public var lastBypassedDateISO: String?
    public var emergencyBypassWeekKey: String?
    public var simulatedBlockedAppNames: [String]

    public init(
        isMorningLockEnabled: Bool = true,
        lockHour: Int = 5,
        lockMinute: Int = 0,
        targetLanguage: TargetLanguage = .spanish,
        tier: FluencyTier = .beginner,
        todayPromptTitle: String = "Morning Coffee Order",
        lastUnlockedDateISO: String? = nil,
        lastBypassedDateISO: String? = nil,
        emergencyBypassWeekKey: String? = nil,
        simulatedBlockedAppNames: [String] = ["TikTok", "Instagram", "YouTube"]
    ) {
        self.isMorningLockEnabled = isMorningLockEnabled
        self.lockHour = lockHour
        self.lockMinute = lockMinute
        self.targetLanguage = targetLanguage
        self.tier = tier
        self.todayPromptTitle = todayPromptTitle
        self.lastUnlockedDateISO = lastUnlockedDateISO
        self.lastBypassedDateISO = lastBypassedDateISO
        self.emergencyBypassWeekKey = emergencyBypassWeekKey
        self.simulatedBlockedAppNames = simulatedBlockedAppNames
    }

    public var formattedLockTime: String {
        var comps = DateComponents()
        comps.hour = lockHour
        comps.minute = lockMinute
        let date = Calendar.current.date(from: comps) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    public func statusForDateISO(_ iso: String) -> DailyUnlockStatus {
        if lastUnlockedDateISO == iso {
            return .unlocked
        }
        if lastBypassedDateISO == iso {
            return .bypassed
        }
        return .locked
    }
}

/// Pure policy governing SayPass's 1/week 10-second hold Emergency Bypass.
public enum EmergencyBypassPolicy {
    public static let holdDurationSeconds: TimeInterval = 10.0

    public static func canUseBypass(
        config: MorningShieldConfig,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        let currentWeek = SayPassCalendar.isoWeekKey(for: date, calendar: calendar)
        return config.emergencyBypassWeekKey != currentWeek
    }

    public static func remainingBypassesThisWeek(
        config: MorningShieldConfig,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        canUseBypass(config: config, on: date, calendar: calendar) ? 1 : 0
    }

    public static func applyBypass(
        to config: MorningShieldConfig,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> MorningShieldConfig {
        var updated = config
        updated.emergencyBypassWeekKey = SayPassCalendar.isoWeekKey(for: date, calendar: calendar)
        updated.lastBypassedDateISO = SayPassCalendar.isoDayString(for: date, calendar: calendar)
        return updated
    }
}

public struct ShieldSelectionSummary: Hashable, Sendable {
    public let applicationCount: Int
    public let categoryCount: Int
    public let webDomainCount: Int

    public init(applicationCount: Int, categoryCount: Int, webDomainCount: Int) {
        self.applicationCount = applicationCount
        self.categoryCount = categoryCount
        self.webDomainCount = webDomainCount
    }

    public var totalCount: Int {
        applicationCount + categoryCount + webDomainCount
    }

    public var isEmpty: Bool {
        totalCount == 0
    }

    public var displaySummary: String {
        guard !isEmpty else { return "No apps selected" }
        var parts: [String] = []
        if applicationCount > 0 {
            parts.append("\(applicationCount) app\(applicationCount == 1 ? "" : "s")")
        }
        if categoryCount > 0 {
            parts.append("\(categoryCount) categor\(categoryCount == 1 ? "y" : "ies")")
        }
        if webDomainCount > 0 {
            parts.append("\(webDomainCount) site\(webDomainCount == 1 ? "" : "s")")
        }
        return parts.joined(separator: ", ")
    }
}

public extension DeviceActivityName {
    static var saypassMorningLock: Self {
        Self("saypass.shield.morning")
    }
}

/// Shared App Group state store read and written by the main app and Screen Time extensions.
/// Keeps extension memory footprint minimal (~5 MB iOS budget).
public enum SayPassShieldStateStore {
    private static let configKey = "saypass.shield.config.v1"
    private static let selectionKey = "saypass.shield.selection.v1"
    private static let engagedKey = "saypass.shield.engaged.v1"

    public static let unlockNotificationIdentifier = "saypass.shield.open.studio"

    public static func loadConfig(defaults: UserDefaults = AppConstants.sharedDefaults) -> MorningShieldConfig {
        guard let data = defaults.data(forKey: configKey),
              let decoded = try? JSONDecoder().decode(MorningShieldConfig.self, from: data)
        else {
            return MorningShieldConfig()
        }
        return decoded
    }

    public static func saveConfig(_ config: MorningShieldConfig, defaults: UserDefaults = AppConstants.sharedDefaults) {
        guard let data = try? JSONEncoder().encode(config) else { return }
        defaults.set(data, forKey: configKey)
    }

    public static func loadSelection(defaults: UserDefaults = AppConstants.sharedDefaults) -> FamilyActivitySelection {
        guard let data = defaults.data(forKey: selectionKey),
              let decoded = try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
        else {
            return FamilyActivitySelection()
        }
        return decoded
    }

    public static func saveSelection(
        _ selection: FamilyActivitySelection,
        defaults: UserDefaults = AppConstants.sharedDefaults
    ) {
        guard let data = try? PropertyListEncoder().encode(selection) else { return }
        defaults.set(data, forKey: selectionKey)
    }

    public static func summary(for selection: FamilyActivitySelection) -> ShieldSelectionSummary {
        ShieldSelectionSummary(
            applicationCount: selection.applicationTokens.count,
            categoryCount: selection.categoryTokens.count,
            webDomainCount: selection.webDomainTokens.count
        )
    }

    public static var isShieldEngaged: Bool {
        get { AppConstants.sharedDefaults.bool(forKey: engagedKey) }
        set { AppConstants.sharedDefaults.set(newValue, forKey: engagedKey) }
    }

    /// Engages ManagedSettings shields unless the user already earned or bypassed today's pass.
    @discardableResult
    public static func applyMorningShieldIfNeeded(
        forDateISO dateISO: String = SayPassCalendar.isoDayString()
    ) -> Bool {
        let config = loadConfig()
        guard config.isMorningLockEnabled else { return false }
        if config.lastUnlockedDateISO == dateISO || config.lastBypassedDateISO == dateISO {
            return false
        }
        applyShieldNow()
        return true
    }

    public static func applyShieldNow() {
        let selection = loadSelection()
        let store = ManagedSettingsStore()

        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil
            : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        isShieldEngaged = true
    }

    public static func clearShield() {
        let store = ManagedSettingsStore()
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        isShieldEngaged = false
    }
}
