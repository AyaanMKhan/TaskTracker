import AppKit
import TaskCore
import UserNotifications

/// Local Mac notifications, with Complete and Snooze on alerts for a single task.
@MainActor
final class MacAlerts: NSObject, UNUserNotificationCenterDelegate {
    weak var model: AppModel?
    private let snoozePrefix = "snooze|"

    // Notifications crash outside an app bundle, such as when run from the command line.
    private var center: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil ? nil : .current()
    }

    func activate() {
        guard let center else { return }
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "task", actions: [
                UNNotificationAction(identifier: "complete", title: "Complete"),
                UNNotificationAction(identifier: "snooze", title: "Snooze 1 hour"),
            ], intentIdentifiers: []),
        ])
    }

    func requestPermission() async -> Bool {
        (try? await center?.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func sync(_ alerts: [PlannedAlert]) async {
        guard let center, let model else { return }
        let pending = await center.pendingNotificationRequests()
        guard !Task.isCancelled else { return }

        let stale = pending.filter { request in
            guard request.identifier.hasPrefix(snoozePrefix) else { return true }
            guard model.board.settings.macAlerts, let (id, day) = Self.task(in: request.content) else { return true }
            return model.isDone(alertID: id, day: day)
        }
        center.removePendingNotificationRequests(withIdentifiers: stale.map(\.identifier))
        if model.openToday.isEmpty { center.removeAllDeliveredNotifications() }

        // The system keeps a limited number of pending alerts, so the soonest go first.
        for alert in alerts.prefix(60) {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            if case .task(let id) = alert.kind {
                content.categoryIdentifier = "task"
                content.userInfo = ["id": id.uuidString, "day": alert.day.ordinal]
            }
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: alert.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: alert.key, content: content, trigger: trigger))
        }
    }

    private static func task(in content: UNNotificationContent) -> (UUID, Day)? {
        guard let text = content.userInfo["id"] as? String, let id = UUID(uuidString: text),
              let ordinal = content.userInfo["day"] as? Int else { return nil }
        return (id, Day(ordinal: ordinal))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let content = response.notification.request.content
        switch response.actionIdentifier {
        case "complete":
            if let (id, day) = Self.task(in: content) { model?.complete(alertID: id, day: day) }
        case "snooze":
            guard let (id, day) = Self.task(in: content) else { return }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(snoozePrefix)\(day)|\(id)", content: content, trigger: trigger))
        default:
            model?.select(nil)
            model?.openMainWindow()
        }
    }
}
