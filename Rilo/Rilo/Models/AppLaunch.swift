import UIKit

/// Opening the app they just unlocked, by its URL scheme (public API,
/// UIApplication.open). Only works when Rilo knows which app it is by
/// name: Apple's Screen Time picks are opaque tokens, so Rilo only knows a
/// name for apps someone named in an older version of Rilo (AppMatch),
/// or demo apps. Unknown app, a whole category, or the open fails → the
/// "you're in. go back to …" screen.
enum AppLaunch {
    /// app name → URL schemes to try, in order
    static let SCHEMES: [String: [String]] = [
        "instagram": ["instagram://"], "youtube": ["youtube://"], "tiktok": ["snssdk1233://", "tiktok://"],
        "snapchat": ["snapchat://"], "netflix": ["nflx://"], "x": ["twitter://", "x://"], "twitter": ["twitter://", "x://"],
        "reddit": ["reddit://"], "discord": ["discord://"], "spotify": ["spotify://"], "roblox": ["roblox://"],
        "pinterest": ["pinterest://"], "facebook": ["fb://"], "whatsapp": ["whatsapp://"], "threads": ["barcelona://"],
        "twitch": ["twitch://"], "tumblr": ["tumblr://"], "bereal": ["bereal://"], "telegram": ["tg://"],
        "messenger": ["fb-messenger://"], "linkedin": ["linkedin://"], "duolingo": ["duolingo://"],
        "hulu": ["hulu://"], "disney+": ["disneyplus://"], "prime video": ["aiv://"], "max": ["hbomax://"],
        "minecraft": ["minecraft://"], "fortnite": ["com.epicgames.fortnite://"], "pokémon go": ["pokemongo://"],
    ]

    /// the app's name, if Rilo knows it (never for a category)
    static func name(for app: String) -> String? {
        if app.hasPrefix("cat-") { return nil }
        if !Apps.isHiddenName(app) { return app.lowercased() }
        return AppMatch.name(for: app)
    }

    static func urls(for app: String) -> [URL] {
        guard let n = name(for: app), let list = SCHEMES[n] else { return [] }
        return list.compactMap(URL.init(string:))
    }

    /// try each scheme; `done(true)` once one opened
    @MainActor
    static func open(_ app: String, done: @escaping @MainActor (Bool) -> Void) {
        let list = urls(for: app)
        func attempt(_ i: Int) {
            guard i < list.count else { done(false); return }
            UIApplication.shared.open(list[i]) { ok in
                Task { @MainActor in ok ? done(true) : attempt(i + 1) }
            }
        }
        attempt(0)
    }
}
