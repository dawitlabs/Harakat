import HarakatCore
import UserNotifications

/// Reminders are set on the phone itself. No server is involved and nothing leaves the device.
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    var onOpen: (AppLink) -> Void = { _ in }
    private let center = UNUserNotificationCenter.current()
    private let planner: ReminderPlanner

    private nonisolated static let linkKey = "link"
    private nonisolated static let itemKey = "item"
    private static let exampleDelay: TimeInterval = 5

    init(catalog: Catalog) {
        planner = ReminderPlanner(catalog: catalog)
        super.init()
        center.delegate = self
        center.setNotificationCategories(Set(catalog.items.filter { $0.kind == .read }.map { item in
            UNNotificationCategory(
                identifier: item.id,
                actions: item.choices.map { UNNotificationAction(identifier: $0.id, title: $0.label, options: .foreground) },
                intentIdentifiers: []
            )
        }))
    }

    func askPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func isRefused() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    func schedule(_ review: ReviewBook, at time: ReminderTime?, today: LocalDay, now: ReminderTime) {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        guard let time else { return }
        for reminder in planner.reminders(review: review, at: time, from: today, now: now) {
            let day = reminder.day
            let moment = DateComponents(
                calendar: Calendar(identifier: .gregorian),
                year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute
            )
            add(reminder, id: "reminder.\(day.year)-\(day.month)-\(day.day)", trigger: UNCalendarNotificationTrigger(dateMatching: moment, repeats: false))
        }
    }

    func sendExample(today: LocalDay) {
        add(planner.example(on: today), id: "example", trigger: UNTimeIntervalNotificationTrigger(timeInterval: Self.exampleDelay, repeats: false))
    }

    private func add(_ reminder: Reminder, id: String, trigger: UNNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        content.userInfo[Self.linkKey] = AppLink.review(first: reminder.item?.id).url?.absoluteString
        if let item = reminder.item {
            content.categoryIdentifier = item.id
            content.userInfo[Self.itemKey] = item.id
        }
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = response.notification.request.content.userInfo
        let link: AppLink?
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            link = (info[Self.linkKey] as? String).flatMap(URL.init(string:)).flatMap(AppLink.init)
        } else {
            link = (info[Self.itemKey] as? String).map { .answer(itemID: $0, choiceID: response.actionIdentifier) }
        }
        if let link { Task { @MainActor in self.onOpen(link) } }
        completionHandler()
    }
}
