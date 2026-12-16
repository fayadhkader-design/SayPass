import Foundation
import Observation
import SwiftData

@Model
public final class DailySessionLog {
    @Attribute(.unique) public var dateISO: String
    public var languageRaw: String
    public var tierRaw: String
    public var statusRaw: String
    public var promptID: String
    public var promptTitle: String
    public var transcript: String
    public var durationSeconds: Int
    public var score: Int
    public var strengthNote: String
    public var improvementTip: String
    public var localClipFilename: String?
    public var sharedToCircle: Bool
    public var completedAt: Date

    public init(
        dateISO: String,
        language: TargetLanguage,
        tier: FluencyTier,
        status: DailyUnlockStatus,
        promptID: String,
        promptTitle: String,
        transcript: String = "",
        durationSeconds: Int = 0,
        score: Int = 0,
        strengthNote: String = "",
        improvementTip: String = "",
        localClipFilename: String? = nil,
        sharedToCircle: Bool = false,
        completedAt: Date = .now
    ) {
        self.dateISO = dateISO
        self.languageRaw = language.rawValue
        self.tierRaw = tier.rawValue
        self.statusRaw = status.rawValue
        self.promptID = promptID
        self.promptTitle = promptTitle
        self.transcript = transcript
        self.durationSeconds = durationSeconds
        self.score = score
        self.strengthNote = strengthNote
        self.improvementTip = improvementTip
        self.localClipFilename = localClipFilename
        self.sharedToCircle = sharedToCircle
        self.completedAt = completedAt
    }

    public var language: TargetLanguage {
        TargetLanguage(rawValue: languageRaw) ?? .spanish
    }

    public var tier: FluencyTier {
        FluencyTier(rawValue: tierRaw) ?? .beginner
    }

    public var status: DailyUnlockStatus {
        DailyUnlockStatus(rawValue: statusRaw) ?? .locked
    }

    public var localClipURL: URL? {
        guard let localClipFilename, !localClipFilename.isEmpty else { return nil }
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return dir.appendingPathComponent("VoiceClips", isDirectory: true)
            .appendingPathComponent(localClipFilename)
    }
}

public struct SessionDaySummary: Hashable, Sendable {
    public let dateISO: String
    public let status: DailyUnlockStatus
    public let durationSeconds: Int

    public init(dateISO: String, status: DailyUnlockStatus, durationSeconds: Int) {
        self.dateISO = dateISO
        self.status = status
        self.durationSeconds = durationSeconds
    }
}

/// Pure streak and 12-week consistency heatmap math.
public enum StreakCalculator {
    public static func currentStreak(
        from summaries: [SessionDaySummary],
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let unlockedDays = Set(
            summaries.filter { $0.status == .unlocked }.map(\.dateISO)
        )
        guard !unlockedDays.isEmpty else { return 0 }

        let todayISO = SayPassCalendar.isoDayString(for: referenceDate, calendar: calendar)
        var cursorDate = referenceDate

        if !unlockedDays.contains(todayISO) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: referenceDate) else {
                return 0
            }
            let yesterdayISO = SayPassCalendar.isoDayString(for: yesterday, calendar: calendar)
            guard unlockedDays.contains(yesterdayISO) else { return 0 }
            cursorDate = yesterday
        }

        var streak = 0
        while true {
            let iso = SayPassCalendar.isoDayString(for: cursorDate, calendar: calendar)
            if unlockedDays.contains(iso) {
                streak += 1
                guard let prev = calendar.date(byAdding: .day, value: -1, to: cursorDate) else { break }
                cursorDate = prev
            } else {
                break
            }
        }
        return streak
    }

    public static func longestStreak(
        from summaries: [SessionDaySummary],
        calendar: Calendar = .current
    ) -> Int {
        let unlockedDates = summaries
            .filter { $0.status == .unlocked }
            .compactMap { SayPassCalendar.date(fromISODay: $0.dateISO, calendar: calendar) }
            .sorted()

        guard !unlockedDates.isEmpty else { return 0 }

        var best = 1
        var running = 1
        for idx in 1..<unlockedDates.count {
            let prev = unlockedDates[idx - 1]
            let curr = unlockedDates[idx]
            let diff = calendar.dateComponents([.day], from: calendar.startOfDay(for: prev), to: calendar.startOfDay(for: curr)).day ?? 0
            if diff == 1 {
                running += 1
                best = max(best, running)
            } else if diff > 1 {
                running = 1
            }
        }
        return best
    }

    public static func totalSpeakingMinutes(from summaries: [SessionDaySummary]) -> Int {
        let totalSeconds = summaries
            .filter { $0.status == .unlocked }
            .reduce(0) { $0 + max(0, $1.durationSeconds) }
        return Int((Double(totalSeconds) / 60.0).rounded())
    }

    /// Generates an aligned `weeks * 7` day grid ending on `referenceDate` (oldest -> newest).
    public static func heatmapDays(
        from summaries: [SessionDaySummary],
        weeks: Int = 12,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> [HeatmapDay] {
        let totalDays = max(7, weeks * 7)
        let byISO = Dictionary(uniqueKeysWithValues: summaries.map { ($0.dateISO, $0) })
        let todayStart = calendar.startOfDay(for: referenceDate)

        var days: [HeatmapDay] = []
        days.reserveCapacity(totalDays)

        for offset in stride(from: -(totalDays - 1), through: 0, by: 1) {
            guard let date = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
            let iso = SayPassCalendar.isoDayString(for: date, calendar: calendar)
            if let entry = byISO[iso] {
                days.append(HeatmapDay(
                    dateISO: iso,
                    date: date,
                    status: entry.status,
                    durationSeconds: entry.durationSeconds
                ))
            } else {
                days.append(HeatmapDay(
                    dateISO: iso,
                    date: date,
                    status: .locked,
                    durationSeconds: 0
                ))
            }
        }
        return days
    }
}

/// Persistent local user settings backed by the shared App Group defaults.
@MainActor
@Observable
public final class UserPreferencesStore {
    private let defaults: UserDefaults

    private enum Keys {
        static let hasCompletedOnboarding = "saypass.pref.onboarded"
        static let displayName = "saypass.pref.displayName"
        static let targetLanguage = "saypass.pref.language"
        static let fluencyTier = "saypass.pref.tier"
        static let appearance = "saypass.pref.appearance"
        static let morningReminderEnabled = "saypass.pref.reminder"
        static let promptOffset = "saypass.pref.promptOffset"
    }

    public var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    public var displayName: String {
        didSet { defaults.set(displayName, forKey: Keys.displayName) }
    }

    public var targetLanguage: TargetLanguage {
        didSet { defaults.set(targetLanguage.rawValue, forKey: Keys.targetLanguage) }
    }

    public var fluencyTier: FluencyTier {
        didSet { defaults.set(fluencyTier.rawValue, forKey: Keys.fluencyTier) }
    }

    public var appearance: AppearancePreference {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    public var morningReminderEnabled: Bool {
        didSet { defaults.set(morningReminderEnabled, forKey: Keys.morningReminderEnabled) }
    }

    public var promptOffset: Int {
        didSet { defaults.set(promptOffset, forKey: Keys.promptOffset) }
    }

    public init(defaults: UserDefaults = AppConstants.sharedDefaults) {
        self.defaults = defaults
        self.hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
        self.displayName = defaults.string(forKey: Keys.displayName) ?? "You"
        self.targetLanguage = TargetLanguage(rawValue: defaults.string(forKey: Keys.targetLanguage) ?? "") ?? .spanish
        self.fluencyTier = FluencyTier(rawValue: defaults.string(forKey: Keys.fluencyTier) ?? "") ?? .beginner
        self.appearance = AppearancePreference(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .dark
        self.morningReminderEnabled = defaults.object(forKey: Keys.morningReminderEnabled) as? Bool ?? true
        self.promptOffset = defaults.integer(forKey: Keys.promptOffset)
    }

    public func resetOnboarding() {
        hasCompletedOnboarding = false
    }
}
