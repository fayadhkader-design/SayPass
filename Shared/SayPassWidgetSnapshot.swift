import Foundation

/// Lightweight offline snapshot written to the shared App Group container so WidgetKit
/// and Dynamic Island Live Activities render instantly without spinning up SwiftData.
public struct SayPassWidgetSnapshot: Codable, Hashable, Sendable {
    public let dateISO: String
    public let language: TargetLanguage
    public let tier: FluencyTier
    public let status: DailyUnlockStatus
    public let currentStreak: Int
    public let totalSpeakingMinutes: Int
    public let promptTitle: String
    public let shieldedItemCount: Int
    public let circleName: String?
    public let circleUnlockedCount: Int
    public let circleMemberCount: Int
    /// Last 28 days oldest -> newest (-1 bypassed, 0 none, 1...4 unlocked intensity)
    public let recentIntensities: [Int]
    public let updatedAt: Date

    public init(
        dateISO: String,
        language: TargetLanguage,
        tier: FluencyTier,
        status: DailyUnlockStatus,
        currentStreak: Int,
        totalSpeakingMinutes: Int,
        promptTitle: String,
        shieldedItemCount: Int,
        circleName: String?,
        circleUnlockedCount: Int,
        circleMemberCount: Int,
        recentIntensities: [Int],
        updatedAt: Date = .now
    ) {
        self.dateISO = dateISO
        self.language = language
        self.tier = tier
        self.status = status
        self.currentStreak = currentStreak
        self.totalSpeakingMinutes = totalSpeakingMinutes
        self.promptTitle = promptTitle
        self.shieldedItemCount = shieldedItemCount
        self.circleName = circleName
        self.circleUnlockedCount = circleUnlockedCount
        self.circleMemberCount = circleMemberCount
        self.recentIntensities = recentIntensities
        self.updatedAt = updatedAt
    }

    public static var placeholder: SayPassWidgetSnapshot {
        SayPassWidgetSnapshot(
            dateISO: SayPassCalendar.isoDayString(),
            language: .spanish,
            tier: .beginner,
            status: .locked,
            currentStreak: 12,
            totalSpeakingMinutes: 46,
            promptTitle: "Morning Coffee Order",
            shieldedItemCount: 3,
            circleName: "Morning Polyglots",
            circleUnlockedCount: 2,
            circleMemberCount: 4,
            recentIntensities: [
                2, 3, 2, 0, 3, 2, 4,
                2, 3, 3, 2, -1, 3, 2,
                4, 2, 3, 2, 3, 4, 2,
                3, 2, 4, 3, 2, 3, 0
            ]
        )
    }
}

public enum SayPassSnapshotStore {
    private static let key = "saypass.widget.snapshot.v1"

    public static func save(_ snapshot: SayPassWidgetSnapshot, defaults: UserDefaults = AppConstants.sharedDefaults) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }

    public static func load(defaults: UserDefaults = AppConstants.sharedDefaults) -> SayPassWidgetSnapshot {
        guard let data = defaults.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(SayPassWidgetSnapshot.self, from: data)
        else {
            return .placeholder
        }
        return snapshot
    }
}
