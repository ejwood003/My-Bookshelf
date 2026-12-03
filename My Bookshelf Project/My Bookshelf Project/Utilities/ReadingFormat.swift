import Foundation

/// Phrasings shared across the screens, so the app speaks with one voice.
enum ReadingFormat {
    /// Turns minutes into something a reader can weigh against their evening.
    static func duration(minutes: Int) -> String {
        if minutes < 60 { return "under an hour" }

        let halves = (Double(minutes) / 30).rounded(.toNearestOrEven) / 2
        let whole = Int(halves.rounded(.down))
        let hasHalf = halves - Double(whole) >= 0.5

        if whole == 0 { return "about half an hour" }
        return hasHalf ? "about \(whole)½ hours" : "about \(whole) hour\(whole == 1 ? "" : "s")"
    }

    static func pluralize(_ count: Int, _ singular: String, plural: String? = nil) -> String {
        "\(count) \(count == 1 ? singular : (plural ?? singular + "s"))"
    }

    static func stars(_ rating: Int?) -> String {
        guard let rating else { return "" }
        return String(repeating: "★", count: rating) + String(repeating: "☆", count: max(5 - rating, 0))
    }

    /// e.g. "a good review" or "5 stars", used inside sentences.
    static func starPhrase(_ rating: Int?) -> String {
        guard let rating else { return "a good review" }
        return "\(rating) star\(rating == 1 ? "" : "s")"
    }

    /// e.g. "September 2026".
    static func monthYear(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }

    /// e.g. "September 14, 2026".
    static func longDay(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).day().year())
    }

    /// e.g. "Sep 14".
    static func shortDay(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }

    static func capitalizingFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}
