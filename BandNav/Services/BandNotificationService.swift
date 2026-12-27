import Foundation
import UserNotifications

final class BandNotificationService {
    static let shared = BandNotificationService()
    private let center = UNUserNotificationCenter.current()
    private let categoryId = "BANDNAV_TURN"

    private init() {
        let category = UNNotificationCategory(
            identifier: categoryId,
            actions: [],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([category])
    }

    func requestPermission() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func currentAuthorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Sends a local notification formatted for Huawei Band 11 via iOS ANCS.
    /// - Parameter replacePrevious: When `false`, each alert uses a fresh ID so
    ///   Huawei Band reliably wakes the screen and vibrates.
    /// - Parameter delaySeconds: Optional delay (useful for locking the phone during testing).
    func send(
        payload: BandNotificationPayload,
        replacePrevious: Bool = false,
        keepOnlyLatestInCenter: Bool = true,
        playSound: Bool = true,
        delaySeconds: TimeInterval = 0
    ) {
        let content = UNMutableNotificationContent()
        content.title = payload.title
        content.body = payload.body
        // Default sound is required on iOS for ANCS vibration on most Huawei bands.
        content.sound = playSound ? .default : nil
        content.categoryIdentifier = categoryId
        content.threadIdentifier = "bandnav-navigation"

        if keepOnlyLatestInCenter && !replacePrevious {
            center.removeAllDeliveredNotifications()
        }

        let identifier = replacePrevious ? "bandnav-active-turn" : "bandnav-\(UUID().uuidString)"
        let trigger: UNNotificationTrigger? = delaySeconds > 0
            ? UNTimeIntervalNotificationTrigger(timeInterval: delaySeconds, repeats: false)
            : nil

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request)
    }

    func clearDelivered() {
        center.removeAllDeliveredNotifications()
    }
}
