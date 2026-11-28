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
        return make(name: application.localizedDisplayName ?? "this app", key: key)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        /* picked on its own → its own rule; otherwise its category's */
        let appKey = application.token.map { RiloTokens.key(for: $0) }
        let catKey = category.token.map { RiloTokens.key(for: $0) }
        let key = appKey.flatMap { RiloShared.rules.apps[$0] != nil ? $0 : nil } ?? catKey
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
    /// the title and subtitle (text + colour), and two buttons' labels and
    /// colours. Nothing else. Every colour is set here (a default one turns
    /// white in dark mode).
    ///
    /// The default blocking, no setup needed. Always the same two buttons:
    ///   "rilo locked tiktok" / "3 opens left today"
    ///   [talk to rilo]  → a notification; tapping it opens Rilo's check-in
    ///                     for this app (ShieldActionExtension)
    ///   [close app]     → closes it; a win, counted when Rilo opens
    private func make(name: String, key: String?) -> ShieldConfiguration {
        let app = name.lowercased()
        let rules = RiloShared.rules
        let rule = key.flatMap { rules.apps[$0] }
        let kicked = key.map { RiloShared.kicked.contains($0) } ?? false
        let canOpen = Self.canOpen(rules, rule)

        let skin = RiloShared.widget?.skin ?? "original"
        let mood = !canOpen || kicked ? "letdown" : "coach"
        /* the square, trimmed panda (Assets rilo-shield-*): as big as the
           shield's fixed icon box allows */
        let icon = UIImage(named: "rilo-shield-\(skin)-\(mood)") ?? UIImage(named: "rilo-shield-original-\(mood)")
            ?? UIImage(named: "rilo-original-\(mood)")

        return ShieldConfiguration(
            backgroundBlurStyle: nil,
            backgroundColor: Self.cream,
            icon: icon,
            title: .init(text: "rilo locked \(app)", color: Self.ink),
            subtitle: .init(text: Self.subtitle(rules: rules, rule: rule, kicked: kicked), color: Self.ink2),
            primaryButtonLabel: .init(text: "talk to rilo", color: .white),
            primaryButtonBackgroundColor: Self.green,
            secondaryButtonLabel: .init(text: "close app", color: Self.ink))
    }

    /// same rule as ShieldActionExtension.canOpen: a Limited app with an
    /// open left and no lock or schedule
    static func canOpen(_ rules: SharedRules, _ rule: SharedApp?) -> Bool {
        guard let rule, rules.scheduleKind == nil, rule.lockKind == nil else { return false }
        return rule.mode == "limited" && rule.opensLeft > 0
    }

    /// one short line under the title: how many opens are left, or why
    /// there are none
    static func subtitle(rules: SharedRules, rule: SharedApp?, kicked: Bool) -> String {
        if let kind = rules.scheduleKind ?? rule?.lockKind,
           ["bedtime", "school", "focus"].contains(kind) {
            let what = kind == "focus" ? "focus block" : kind == "school" ? "school hours" : "bedtime"
            return rules.scheduleKind != nil ? "\(what) · opens again at \(fmtClock(rules.scheduleUntil))" : what
        }
        if rule?.mode == "blocked" || rule?.lockKind == "blocked" { return "blocked today" }
        if kicked { return "time's up. " + opensText(rule?.opensLeft ?? 0) }
        if rule?.mode == "limited" { return opensText(rule?.opensLeft ?? 0) }
        return "tell rilo what it's for first"
    }

    /// "3 opens left today", "2½ opens left today", "no opens left today"
    static func opensText(_ left: Double) -> String {
        if left <= 0 { return "no opens left today" }
        if left == 0.5 { return "½ an open left today" }
        let whole = Int(left)
        let n = "\(whole)\(left - Double(whole) >= 0.5 ? "½" : "")"
        return "\(n) \(left == 1 ? "open" : "opens") left today"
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
