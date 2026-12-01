import UIKit
import ManagedSettings
import ManagedSettingsUI

/// Target: RiloShieldConfiguration (Shield Configuration Extension).
/// Also needs Shared/AppGroup.swift, Shared/RiloShared.swift, Shared/RiloTokens.swift,
/// and the Rilo images rilo-original-coach / rilo-original-letdown (tick the
/// app's Assets.xcassets for this target too).
///
/// Rilo's copy from Shield.jsx / ShieldView.swift, one-to-one. A real shield
/// can only show a picture, a title, one line and two buttons, which is
/// exactly why the web's shield was designed that bare.
nonisolated final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    // RiloColors.swift
    private static let ink = UIColor(red: 0x12 / 255, green: 0x30 / 255, blue: 0x1A / 255, alpha: 1)    // RC.ink
    private static let ink2 = UIColor(red: 0x2C / 255, green: 0x4A / 255, blue: 0x36 / 255, alpha: 1)   // RC.ink2
    /// RC.greenDeep: white text on it stays readable (RC.green is too light)
    private static let green = UIColor(red: 0x2E / 255, green: 0x8B / 255, blue: 0x3E / 255, alpha: 1)
    /// RC.card, Rilo's cream
    private static let cream = UIColor(red: 0xFF / 255, green: 0xFB / 255, blue: 0xF1 / 255, alpha: 1)

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        let key = application.token.map { RiloTokens.key(for: $0) }
        RiloShared.learnAppName(application.localizedDisplayName, key: key)
        return make(name: application.localizedDisplayName ?? "this app", key: key)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        /* picked on its own → its own rule; otherwise its category's */
        let appKey = application.token.map { RiloTokens.key(for: $0) }
        let catKey = category.token.map { RiloTokens.key(for: $0) }
        let key = appKey.flatMap { RiloShared.rules.apps[$0] != nil ? $0 : nil } ?? catKey
        /* the app's own token, never the category's: the name is the app's */
        RiloShared.learnAppName(application.localizedDisplayName, key: appKey)
        return make(name: application.localizedDisplayName ?? category.localizedDisplayName ?? "this app", key: key)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        make(name: webDomain.domain ?? "this site", key: nil)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        make(name: webDomain.domain ?? "this site", key: category.token.map { RiloTokens.key(for: $0) })
    }

    // MARK: what the shield says

    /// Apple lets a shield set: the background colour and blur, one icon,
    /// the title and subtitle (text + colour), and up to two buttons' labels
    /// and colours. Nothing else. Every colour is set here (a default one
    /// turns white in dark mode).
    ///
    /// The default blocking, no setup needed:
    ///   "rilo locked tiktok"
    ///   "open rilo to unlock · rilo stopped you 3x today"
    ///   [open rilo]  a notification ("tap to unlock tiktok") that opens
    ///                Rilo on the unlock screen, and the app closes
    ///                (ShieldActionExtension). With notifications off the
    ///                line says "open rilo to unlock" and opening Rilo within
    ///                10 minutes still lands there (openFromRecentShield).
    private func make(name: String, key: String?) -> ShieldConfiguration {
        let app = name.lowercased()
        let rules = RiloShared.rules
        let rule = key.flatMap { rules.apps[$0] }
        let kicked = key.map { RiloShared.kicked.contains($0) } ?? false
        let canOpen = Self.canOpen(rules, rule)
        /* this look at the shield counts (and Rilo will open on it) */
        let hits = key.map { RiloShared.recordShieldHit($0) }

        let skin = RiloShared.widget?.skin ?? "original"
        let mood = !canOpen || kicked ? "letdown" : "coach"
        /* the square, trimmed panda (Assets rilo-shield-*): as big as the
           shield's fixed icon box allows */
        let icon = UIImage(named: "rilo-shield-\(skin)-\(mood)") ?? UIImage(named: "rilo-shield-original-\(mood)")
            ?? UIImage(named: "rilo-original-\(mood)")

        var subtitle = Self.subtitle(rules: rules, rule: rule, kicked: kicked,
                                     notifications: RiloShared.notificationsOn)
        /* a blank line, then the count with its face */
        if let hits { subtitle += "\n\nrilo stopped you \(hits)x today \(Self.face(hits))" }

        /* always light, whatever the phone's mode: a light blur under
           Rilo's cream (nil means the system's own material, which is dark
           grey in dark mode and swallowed the cream) */
        return ShieldConfiguration(
            backgroundBlurStyle: .extraLight,
            backgroundColor: Self.cream,
            icon: icon,
            title: .init(text: "rilo locked \(app)", color: Self.ink),
            subtitle: .init(text: subtitle, color: Self.ink2),
            primaryButtonLabel: .init(text: "open rilo", color: .white),
            primaryButtonBackgroundColor: Self.green,
            /* a way out that isn't "open rilo" (RILO_RULES §5) */
            secondaryButtonLabel: .init(text: "not now", color: Self.ink2))
    }

    /// a Limited app with an open left, or a plan app (daily limit /
    /// block time) with time left, and no lock or schedule
    static func canOpen(_ rules: SharedRules, _ rule: SharedApp?) -> Bool {
        guard let rule, rules.scheduleKind == nil, rule.lockKind == nil else { return false }
        /* daily limit / block time apps ("free"): open when nothing locks
           them (the lock kind covers the pool running out) */
        if rule.mode == "free" { return rule.minutesPerOpen > 0 }
        return rule.mode == "limited" && rule.opensLeft + (rules.bonusOpensLeft ?? 0) > 0
    }

    /// 1 👀 · 2–3 😬 · 4–5 😤 · 6–9 😡 · 10+ 🫠
    static func face(_ n: Int) -> String {
        switch n {
        case ..<2: return "👀"
        case 2...3: return "😬"
        case 4...5: return "😤"
        case 6...9: return "😡"
        default: return "🫠"
        }
    }

    /// why it's locked, always ending in "open rilo"
    static func subtitle(rules: SharedRules, rule: SharedApp?, kicked: Bool, notifications: Bool) -> String {
        if let kind = rules.scheduleKind ?? rule?.lockKind,
           ["bedtime", "school", "focus"].contains(kind) {
            let what = kind == "focus" ? "focus time" : kind == "school" ? "school hours" : "bedtime"
            let until = rules.scheduleKind != nil ? ". locked till \(fmtClock(rules.scheduleUntil))" : ""
            return "\(what)\(until). open rilo"
        }
        if rule?.mode == "blocked" || rule?.lockKind == "blocked" { return "blocked today. open rilo" }
        if rule?.lockKind == "habits" { return "do your habits to unlock. open rilo" }
        if rule?.mode == "limited" && (rule?.opensLeft ?? 0) + (rules.bonusOpensLeft ?? 0) <= 0 { return "no opens left today. open rilo" }
        if rule?.lockKind == "dailylimit" { return "daily limit hit. open rilo" }
        if kicked { return notifications ? "time's up. tap open rilo" : "time's up. open rilo to unlock" }
        return notifications ? "tap open rilo to unlock" : "open rilo to unlock"
    }

    /// Addons.fmtClock: "07:00" → "7:00am", "15:30" → "3:30pm"
    private static func fmtClock(_ hhmm: String?) -> String {
        let p = (hhmm ?? "").split(separator: ":").compactMap { Int($0) }
        let t = p.count == 2 ? p[0] * 60 + p[1] : 0
        let h = t / 60
        let h12 = h % 12 == 0 ? 12 : h % 12
        return "\(h12):\(String(format: "%02d", t % 60))\(h >= 12 ? "pm" : "am")"
    }
}
