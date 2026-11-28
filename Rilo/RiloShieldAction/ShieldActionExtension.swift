import Foundation
import ManagedSettings

/// Target: RiloShieldAction (Shield Action Extension).
/// Also needs Shared/AppGroup.swift, Shared/RiloShared.swift, Shared/RiloTokens.swift.
///
/// The shield has one button, "ok" (ShieldConfigurationExtension draws
/// it): it closes the app. No notifications. Unlocking happens in Rilo:
/// the shield hit is saved in the App Group, and opening Rilo in the next
/// 10 minutes goes straight to "unlock <app>?".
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

    /// "ok": remember the hit (in case the shield's own count didn't save;
    /// the same look is never counted twice) and close the app
    private func respond(_ key: String, _ completionHandler: @escaping (ShieldActionResponse) -> Void) {
        RiloShared.shieldWaits[key] = nil
        RiloShared.recordShieldHit(key)
        completionHandler(.close)
    }
}
