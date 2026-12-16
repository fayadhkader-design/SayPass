import Foundation
import ManagedSettings
import UserNotifications

/// Intercepts taps on SayPass's Screen Time shield and posts an immediate banner
/// deep-linking straight into the Speaking Studio.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        route(action: action, completionHandler: completionHandler)
    }

    override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        route(action: action, completionHandler: completionHandler)
    }

    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        route(action: action, completionHandler: completionHandler)
    }

    private func route(
        action: ShieldAction,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        switch action {
        case .primaryButtonPressed:
            completionHandler(.close)
        case .secondaryButtonPressed:
            let config = SayPassShieldStateStore.loadConfig()
            let content = UNMutableNotificationContent()
            content.title = "Ready for your SayPass?"
            content.body = "Tap to speak \(config.tier.targetSpeakingSeconds)s of \(config.targetLanguage.displayName) and unlock for the day."
            content.sound = .default
            content.userInfo = [
                "deepLink": AppConstants.DeepLink.speakStudioURL.absoluteString
            ]

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
            let request = UNNotificationRequest(
                identifier: SayPassShieldStateStore.unlockNotificationIdentifier,
                content: content,
                trigger: trigger
            )

            nonisolated(unsafe) let finish = completionHandler
            UNUserNotificationCenter.current().add(request) { _ in
                finish(.close)
            }
        @unknown default:
            completionHandler(.close)
        }
    }
}
