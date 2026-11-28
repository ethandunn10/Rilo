import Foundation
import ManagedSettings
import UserNotifications

/// Target: RiloShieldAction (Shield Action Extension).
/// Also needs Shared/AppGroup.swift, Shared/RiloShared.swift, Shared/RiloTokens.swift.
///
/// The shield's two buttons (ShieldConfigurationExtension draws them):
///
///   "talk to rilo"   sends a notification at once ("talk to rilo about
///                    tiktok") and closes the app. Tapping the notification
///                    opens Rilo straight on that app's check-in
///                    (RiloNotifications reads `rilo.shieldTapped`). A
///                    shieldTapped event in the App Group is the backup: if
///                    they open Rilo themselves within 10 minutes, it still
///                    lands on the check-in.
///   "close app"      closes the app; a win, counted when Rilo opens.
nonisolated final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, key: RiloTokens.key(for: application), completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        /* Rilo doesn't limit websites on their own */
        completionHandler(.close)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, key: RiloTokens.key(for: category), completionHandler)
    }

    /// the same test the shield's text uses (ShieldConfigurationExtension.canOpen)
    static func canOpen(_ rules: SharedRules, _ rule: SharedApp?) -> Bool {
        guard let rule, rules.scheduleKind == nil, rule.lockKind == nil else { return false }
        return rule.mode == "limited" && rule.opensLeft > 0
    }

    private func respond(_ action: ShieldAction, key: String,
                         _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            /* "talk to rilo": the backup event, then the notification. The
               extension can be stopped the moment it answers, so answer
               only once iOS has the notification. */
            RiloShared.shieldWaits[key] = nil
            RiloShared.post(SharedEvent(kind: "shieldTapped", app: key, at: RiloShared.nowMs))
            nonisolated(unsafe) let finish = completionHandler
            notifyTalk(key) { finish(.close) }
        case .secondaryButtonPressed:
            /* "close app": a win, counted by the app when it next opens */
            RiloShared.shieldWaits[key] = nil
            RiloShared.post(SharedEvent(kind: "shieldNeverMind", app: key, at: RiloShared.nowMs))
            completionHandler(.close)
        default:   /* newer SDKs add submenu items; Rilo has none */
            completionHandler(.close)
        }
    }

    /// "talk to rilo about tiktok" right now. Tapping it opens Rilo on that
    /// app's check-in (the key rides in `rilo.shieldTapped`).
    private func notifyTalk(_ key: String, then done: @escaping @Sendable () -> Void) {
        let content = UNMutableNotificationContent()
        let name = RiloShared.userName(key)
        content.title = "talk to rilo" + (name.map { " about \($0)" } ?? "")
        content.body = "tap here. tell rilo what you're opening it for."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.threadIdentifier = "rilo-shield"
        content.userInfo = ["rilo.shieldTapped": key]
        /* the same id each time: a newer one replaces the old one */
        let request = UNNotificationRequest(identifier: "rilo-shield", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in done() }
    }
}
