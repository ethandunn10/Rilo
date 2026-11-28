import Foundation
import ManagedSettings
import UserNotifications

/// Target: RiloShieldAction (Shield Action Extension).
/// Also needs Shared/AppGroup.swift, Shared/RiloShared.swift, Shared/RiloTokens.swift.
///
/// The shield has one button, "open rilo" (ShieldConfigurationExtension
/// draws it). Tapping it records the hit, sends a notification right away
/// ("tap to unlock instagram") whose tap opens Rilo on that app's unlock
/// screen (RiloNotifications reads `rilo.unlock`), and closes the app.
/// Notifications off: the hit is still saved, and opening Rilo in the next
/// 10 minutes goes to the same screen.
nonisolated final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(RiloTokens.key(for: application), completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        /* Rilo doesn't limit websites on their own */
        completionHandler(.close)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(RiloTokens.key(for: category), completionHandler)
    }

    private func respond(_ key: String, _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        RiloShared.shieldWaits[key] = nil
        RiloShared.recordShieldHit(key)
        /* the extension can be stopped the moment it answers, so answer
           once iOS has the notification */
        nonisolated(unsafe) let finish = completionHandler
        notify(key) { finish(.close) }
    }

    /// "👆 tap here to unlock instagram", from Rilo, right now (no trigger:
    /// delivered the moment it's added). The name is the one
    /// they typed in Rilo (Apple never tells Rilo it), else "your app".
    private func notify(_ key: String, then done: @escaping @Sendable () -> Void) {
        let content = UNMutableNotificationContent()
        content.title = "rilo"
        content.body = "👆 tap here to unlock \(RiloShared.userName(key) ?? "your app")"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.relevanceScore = 1
        content.threadIdentifier = "rilo-unlock"
        content.userInfo = ["rilo.unlock": key]
        /* the same id each time: a newer one replaces the old one */
        let request = UNNotificationRequest(identifier: "rilo-unlock", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in done() }
    }
}
