import UIKit
import UserNotifications

final class RestTimer {
    static let shared = RestTimer()
    private(set) var endDate: Date?
    private let nid = "rest-timer"

    var remaining: Int {
        guard let e = endDate else { return 0 }
        return max(0, Int(ceil(e.timeIntervalSinceNow)))
    }

    func start(_ seconds: Int) {
        cancel()
        guard seconds > 0 else { return }
        endDate = Date().addingTimeInterval(TimeInterval(seconds))
        let c = UNMutableNotificationContent()
        c.title = "Rest over"
        c.body = "Time for your next set."
        c.sound = UNNotificationSound.default
        let t = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: nid, content: c, trigger: t))
    }

    func cancel() {
        endDate = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [nid])
    }

    func finish() { endDate = nil }
}
