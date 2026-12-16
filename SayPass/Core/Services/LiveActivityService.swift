import ActivityKit
import Foundation
import Observation

/// Manages the Lock Screen & Dynamic Island Live Activity reflecting morning lock status.
@MainActor
@Observable
public final class LiveActivityService {
    public private(set) var isActivityRunning = false

    public init() {
        isActivityRunning = !Activity<SayPassActivityAttributes>.activities.isEmpty
    }

    public func syncActivity(
        status: DailyUnlockStatus,
        language: TargetLanguage,
        tier: FluencyTier,
        promptTitle: String,
        currentStreak: Int
    ) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            isActivityRunning = false
            return
        }

        let state = SayPassActivityAttributes.ContentState(
            status: status,
            languageName: language.displayName,
            languageCode: language.shortCode,
            targetSeconds: tier.targetSpeakingSeconds,
            promptTitle: promptTitle,
            currentStreak: currentStreak
        )

        let existing = Activity<SayPassActivityAttributes>.activities
        if status == .locked {
            if let current = existing.first {
                await current.update(ActivityContent(state: state, staleDate: nil))
                isActivityRunning = true
            } else {
                let attributes = SayPassActivityAttributes(dateISO: SayPassCalendar.isoDayString())
                do {
                    _ = try Activity.request(
                        attributes: attributes,
                        content: ActivityContent(state: state, staleDate: nil),
                        pushType: nil
                    )
                    isActivityRunning = true
                } catch {
                    isActivityRunning = false
                }
            }
        } else {
            for activity in existing {
                await activity.end(
                    ActivityContent(state: state, staleDate: nil),
                    dismissalPolicy: .after(.now.addingTimeInterval(30))
                )
            }
            isActivityRunning = false
        }
    }
}
