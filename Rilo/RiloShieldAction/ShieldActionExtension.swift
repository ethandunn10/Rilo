import Foundation
import ManagedSettings
import UserNotifications

/// Target: RiloShieldAction (Shield Action Extension).
/// Also needs Shared/AppGroup.swift, Shared/RiloShared.swift, Shared/RiloTokens.swift.
///
/// The shield has "open rilo" and "not now" (closes, counts as a no). "open rilo" (ShieldConfigurationExtension
/// draws it). Tapping it records the hit (Rilo opens on that app's
/// "unlock it?"), then with RiloFlags.OPEN_RILO_DIRECT opens Rilo itself,
/// with a "👆 tap here to unlock …" notification as a backup a moment
/// later (Rilo cancels it when it opens). Flag off: the notification right
/// away, and the app closes. Its tap opens the same screen
/// (RiloNotifications reads `rilo.unlock`).
nonisolated final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        if action == .secondaryButtonPressed { return notNow(RiloTokens.key(for: application), completionHandler) }
        respond(RiloTokens.key(for: application), completionHandler)
    }

    /// "not now": the app closes, and Rilo counts it as saying no
    private func notNow(_ key: String, _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        /* they said no: opening Rilo in the next 10 min shouldn't land on
           "unlock <app>?" (the shield saved the hit when it showed) */
        var hits = RiloShared.shieldHits
        if hits.lastApp == key {
            hits.lastApp = nil
            RiloShared.shieldHits = hits
        }
        RiloShared.post(SharedEvent(kind: "shieldNeverMind", app: key, at: RiloShared.nowMs))
        completionHandler(.close)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        /* Rilo doesn't limit websites on their own */
        completionHandler(.close)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        if action == .secondaryButtonPressed { return notNow(RiloTokens.key(for: category), completionHandler) }
        respond(RiloTokens.key(for: category), completionHandler)
    }

    private func respond(_ key: String, _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        RiloShared.shieldWaits[key] = nil
        /* the hit is what Rilo opens on ("unlock it?" for this app) */
        RiloShared.recordShieldHit(key)
        nonisolated(unsafe) let finish = completionHandler
        /* notifications off: nothing to send. The direct open doesn't need
           them; with the flag off the shield says "open rilo to unlock" */
        guard RiloShared.notificationsOn else {
            completionHandler(RiloFlags.OPEN_RILO_DIRECT ? .openParentalControlsApp : .close)
            return
        }
        if RiloFlags.OPEN_RILO_DIRECT {
            /* straight into Rilo (public API, iOS 26.5+). The notification
               waits a moment as the backup: if Rilo opens, it cancels it
               (RiloNotifications.cancelUnlockBackup) before it shows. */
            RiloShared.directOpenAt = RiloShared.nowMs
            notify(key, after: Self.BACKUP_DELAY) { finish(.openParentalControlsApp) }
        } else {
            /* notification only, right away; the app closes */
            notify(key, after: nil) { finish(.close) }
        }
    }

    /// how long the backup notification waits for Rilo to open first
    static let BACKUP_DELAY: TimeInterval = 4

    /// "👆 tap here to unlock instagram", from Rilo, right now (no trigger:
    /// delivered the moment it's added). The name is the one
    /// they typed in Rilo (Apple never tells Rilo it), else "your app".
    private func notify(_ key: String, after delay: TimeInterval?, then done: @escaping @Sendable () -> Void) {
        let content = UNMutableNotificationContent()
        content.title = "rilo"
        content.body = "👆 tap here to unlock \(RiloShared.userName(key) ?? "your app")"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.relevanceScore = 1
        content.threadIdentifier = "rilo-unlock"
        content.userInfo = ["rilo.unlock": key]
        /* the same id each time: a newer one replaces the old one */
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        let request = UNNotificationRequest(identifier: RiloShared.UNLOCK_NOTE_ID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in done() }
    }
}
