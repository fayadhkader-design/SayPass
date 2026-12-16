import Foundation
import Observation
import UserNotifications

/// Schedules gentle morning reminders and forwards Shield deep-link taps
/// (`saypass://speak`) straight into the Speaking Studio.
@MainActor
@Observable
public final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    public private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    public var onDeepLink: ((URL) -> Void)?

    private static let morningReminderID = "saypass.morning.reminder"

    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func refreshStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    @discardableResult
    public func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .badge, .sound]
        )) ?? false
        await refreshStatus()
        return granted
    }

    public func scheduleMorningReminder(
        hour: Int,
        minute: Int,
        language: TargetLanguage,
        targetSeconds: Int
    ) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.morningReminderID])

        let content = UNMutableNotificationContent()
        content.title = language.morningGreeting
        content.body = "Speak \(targetSeconds)s of \(language.displayName) to unlock your apps for the day."
        content.sound = .default
        content.userInfo = ["deepLink": AppConstants.DeepLink.speakStudioURL.absoluteString]

        let reminderHour = min(21, max(6, hour + 2))
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: reminderHour, minute: minute),
            repeats: true
        )
        let request = UNNotificationRequest(
            identifier: Self.morningReminderID,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    public func cancelMorningReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [Self.morningReminderID]
        )
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        if let raw = userInfo["deepLink"] as? String, let url = URL(string: raw) {
            await MainActor.run {
                self.onDeepLink?(url)
            }
        }
    }
}
