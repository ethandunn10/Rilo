import Foundation
import FoundationModels

/// An emoji for something they typed under "other" ("running" → 🏃,
/// "writing" → ✍️). A quick list first, then Apple's on-device model, then
/// ✨. What the model picks is saved so it's asked once per word.
enum HobbyEmoji {
    private static let KEY = "rilo.hobbyEmoji"

    static let LIST: [String: String] = [
        "running": "🏃", "run": "🏃", "jogging": "🏃", "writing": "✍️", "journaling": "📓", "fishing": "🎣",
        "hunting": "🦌", "swimming": "🏊", "biking": "🚴", "cycling": "🚴", "skating": "🛹", "skateboarding": "🛹",
        "surfing": "🏄", "skiing": "⛷️", "snowboarding": "🏂", "hiking": "🥾", "walking": "🚶", "climbing": "🧗",
        "boxing": "🥊", "wrestling": "🤼", "martial arts": "🥋", "karate": "🥋", "yoga": "🧘", "dance": "💃",
        "dancing": "💃", "volleyball": "🏐", "hockey": "🏒", "lacrosse": "🥍", "track": "🏃", "cheer": "📣",
        "baking": "🧁", "cooking": "🍳", "chess": "♟️", "puzzles": "🧩", "camping": "🏕️", "gardening": "🌱",
        "sewing": "🧵", "knitting": "🧶", "crochet": "🧶", "pottery": "🏺", "woodworking": "🪚", "cars": "🚗",
        "fixing cars": "🔧", "drums": "🥁", "violin": "🎻", "bible": "📖", "church": "⛪️", "praying": "🙏",
        "pets": "🐶", "dog": "🐶", "walking my dog": "🐕", "horses": "🐴", "riding": "🐴", "study": "📚",
        "studying": "📚", "homework": "📝", "volunteering": "🤝", "magic": "🪄", "sleep": "😴", "golf": "⛳️",
        "basketball": "🏀", "soccer": "⚽️", "football": "🏈", "baseball": "⚾️", "tennis": "🎾", "gym": "🏋️",
    ]

    /// right now: saved pick, the list, a word inside it ("trail running"), or ✨
    static func get(_ word: String) -> String {
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if let e = saved[w] { return e }
        if let e = LIST[w] ?? OptionTiles.emoji(w) { return e }
        for part in w.split(separator: " ").reversed() {
            if let e = LIST[String(part)] { return e }
        }
        return "✨"
    }

    /// the model's pick when the list doesn't know the word (nil = keep ✨)
    static func smart(_ word: String) async -> String? {
        let w = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard get(w) == "✨", SystemLanguageModel.default.isAvailable else { return nil }
        let session = LanguageModelSession(model: SystemLanguageModel.default,
                                           instructions: "you pick one emoji that best shows a hobby or activity. reply with only that one emoji, nothing else.")
        guard let reply = try? await session.respond(to: "hobby: \(w)").content,
              let e = firstEmoji(reply) else { return nil }
        var all = saved
        all[w] = e
        UserDefaults.standard.set(all, forKey: KEY)
        return e
    }

    private static var saved: [String: String] {
        (UserDefaults.standard.dictionary(forKey: KEY) as? [String: String]) ?? [:]
    }

    private static func firstEmoji(_ s: String) -> String? {
        for c in s {
            guard let first = c.unicodeScalars.first, first.properties.isEmoji else { continue }
            if first.properties.isEmojiPresentation || c.unicodeScalars.count > 1 { return String(c) }
        }
        return nil
    }
}
