import Observation
import UserNotifications

/// The app's notification centre delegate. iOS Settings shows a link to the app's own notification
/// settings on its notification page (asked for with `.providesAppNotificationSettings`). Tapping it
/// opens the app with this set, and RootView goes to the Notifications screen. Taps on the app's
/// notifications are counted for analytics.
@MainActor
@Observable
final class NotificationSettingsLink: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationSettingsLink()

    var isRequested = false
    /// When one of the app's notifications was last tapped, so the ratings prompt can leave that
    /// visit alone.
    private(set) var lastOpenedAt: Date?

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        openSettingsFor notification: UNNotification?
    ) {
        Task { @MainActor in self.isRequested = true }
    }

    /// One of the app's notifications was tapped: counted as `notification_opened` by its kind.
    ///
    /// UIKit must get the completion handler back on the main thread. The `async` form of this
    /// method called it from whichever thread the task ended on, and UIKit threw "Call must be made on main thread",
    /// crashing 1.0.10 when a tap opened the app from closed (Nov 21 and 29). So this takes the
    /// handler and calls it on the main queue itself.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let isTap = response.actionIdentifier == UNNotificationDefaultActionIdentifier
        let category = response.notification.request.content.categoryIdentifier
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if isTap { self.notificationTapped(category: category) }
            }
            completionHandler()
        }
    }

    private func notificationTapped(category: String) {
        lastOpenedAt = Date()
        if let kind = NotificationKind.allCases.first(where: {
            WeatherNotificationScheduler.threadIdentifier($0) == category
        }) {
            AnalyticsRepository.shared.logNotificationOpened(kind)
        }
    }

    #if DEBUG
    /// Debug builds only: show them with the app open too, for the samples. Release builds keep
    /// the system default, which doesn't. Like `didReceive`, it hands the answer back on the main
    /// thread rather than using the `async` form.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        DispatchQueue.main.async { completionHandler([.banner, .list, .sound]) }
    }
    #endif
}
