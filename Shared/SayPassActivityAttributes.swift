import ActivityKit
import Foundation

/// ActivityKit attributes powering Lock Screen and Dynamic Island status while
/// morning apps remain shielded until the user earns their daily SayPass.
public struct SayPassActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public let status: DailyUnlockStatus
        public let languageName: String
        public let languageCode: String
        public let targetSeconds: Int
        public let promptTitle: String
        public let currentStreak: Int

        public init(
            status: DailyUnlockStatus,
            languageName: String,
            languageCode: String,
            targetSeconds: Int,
            promptTitle: String,
            currentStreak: Int
        ) {
            self.status = status
            self.languageName = languageName
            self.languageCode = languageCode
            self.targetSeconds = targetSeconds
            self.promptTitle = promptTitle
            self.currentStreak = currentStreak
        }
    }

    public let dateISO: String

    public init(dateISO: String) {
        self.dateISO = dateISO
    }
}
