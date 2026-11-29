import Foundation
import UserNotifications
import Observation
import OpenMealCore

@MainActor @Observable final class NativeNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NativeNotifications()
    private let center = UNUserNotificationCenter.current()
    var lastError: String?
    var route: String?
    private var pendingState: StoreState?
    private var isRefreshing = false
    override init() { super.init(); center.delegate = self }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let destination = response.notification.request.content.userInfo["route"] as? String
        await MainActor.run { self.route = destination }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
    func requestPermission() async throws { _ = try await center.requestAuthorization(options: [.alert, .sound, .badge]) }
    func refresh(state: StoreState) async {
        pendingState = state
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        while let next = pendingState {
            pendingState = nil
            await apply(state: next)
        }
    }
    private func apply(state: StoreState) async {
        let settings = await center.notificationSettings()
        let existing = await center.pendingNotificationRequests()
        let owned = existing.filter { $0.identifier.hasPrefix("openmeal.") }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { center.removePendingNotificationRequests(withIdentifiers: owned.map(\.identifier)); return }
        do {
            let unrelatedCount = existing.count - owned.count
            let reminders = try ReminderPlanner.schedule(state: state, now: .now, limit: min(60, max(0, 64 - unrelatedCount)))
            let desired = Set(reminders.map(\.id))
            center.removePendingNotificationRequests(withIdentifiers: owned.filter { !desired.contains($0.identifier) }.map(\.identifier))
            for reminder in reminders {
                let content = UNMutableNotificationContent(); content.title = reminder.title; content.body = reminder.body; content.sound = .default; content.userInfo = ["route": reminder.route]
                let interval = reminder.fireDate.timeIntervalSinceNow
                guard interval > 0 else { continue }
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
                try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
            }
            lastError = nil
        } catch { lastError = "Some reminders could not be scheduled: " + error.localizedDescription }
    }
}
