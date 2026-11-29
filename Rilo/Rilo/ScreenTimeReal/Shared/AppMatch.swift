import Foundation

/// Which real app each picked Screen Time token is, as the USER told Rilo
/// ("which app is this?" in onboarding). Apple never gives Rilo an app's
/// name: the picker hands out sealed tokens. The only names Rilo knows are
/// the ones the person picked from this list (or typed under "other").
/// They're saved in the App Group on the phone and never leave it.
///
/// Used for: the Shortcuts check-in (its app parameter → the token to
/// unlock), the URL to send them back into the app, and the name Rilo's
/// own screens show instead of "this app".
nonisolated struct KnownApp: Equatable, Sendable, Identifiable {
    var id: String
    var name: String
}

nonisolated enum AppMatch {
    /// the one-tap list in the matching step, most common first
    static let KNOWN: [KnownApp] = [
        KnownApp(id: "instagram", name: "instagram"),
        KnownApp(id: "tiktok", name: "tiktok"),
        KnownApp(id: "youtube", name: "youtube"),
        KnownApp(id: "snapchat", name: "snapchat"),
        KnownApp(id: "x", name: "x"),
        KnownApp(id: "reddit", name: "reddit"),
        KnownApp(id: "facebook", name: "facebook"),
        KnownApp(id: "threads", name: "threads"),
        KnownApp(id: "pinterest", name: "pinterest"),
        KnownApp(id: "discord", name: "discord"),
        KnownApp(id: "twitch", name: "twitch"),
        KnownApp(id: "netflix", name: "netflix"),
        KnownApp(id: "whatsapp", name: "whatsapp"),
        KnownApp(id: "roblox", name: "roblox"),
        KnownApp(id: "spotify", name: "spotify"),
    ]

    /// other things people type for the same app
    static let ALIASES = ["twitter": "x", "insta": "instagram", "ig": "instagram", "yt": "youtube",
                          "fb": "facebook", "snap": "snapchat"]

    static func known(_ id: String?) -> KnownApp? {
        guard let raw = id?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else { return nil }
        let id = ALIASES[raw] ?? raw
        return KNOWN.first { $0.id == id }
    }

    private static let KEY = "rilo.appMatches"
    nonisolated(unsafe) private static var cache: [String: String]? = nil

    /// token key → known app id ("instagram") or a typed name ("duolingo")
    static var all: [String: String] {
        get {
            if let cache { return cache }
            let read = (AppGroup.defaults.dictionary(forKey: KEY) as? [String: String]) ?? [:]
            cache = read
            return read
        }
        set {
            cache = newValue
            AppGroup.defaults.set(newValue, forKey: KEY)
        }
    }

    /// what the user said this token is (nil → not matched yet)
    static func name(for key: String) -> String? {
        /* demo Screen Time keys ARE the names */
        if known(key) != nil { return key }
        return all[key]
    }

    static func set(_ name: String?, for key: String) {
        var m = all
        let clean = name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let clean, !clean.isEmpty { m[key] = clean } else { m.removeValue(forKey: key) }
        all = m
    }

    /// the token key the user matched to `name` (the check-in's parameter)
    static func key(for name: String, among keys: [String]) -> String? {
        let n = name.lowercased()
        return keys.first { Self.name(for: $0) == n } ?? keys.first { $0 == n }
    }

}
