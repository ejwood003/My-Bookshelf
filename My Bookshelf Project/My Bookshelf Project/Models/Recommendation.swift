import Foundation

/// The four moods on the Choose What to Read screen.
enum PickerMood: String, CaseIterable, Identifiable {
    case anyMood
    case shortRead
    case familiar
    case surprise

    var id: Self { self }

    var label: String {
        switch self {
        case .anyMood: "Anything"
        case .shortRead: "A short read"
        case .familiar: "Something familiar"
        case .surprise: "Surprise me"
        }
    }

    /// Short enough to sit in a segmented control on a phone.
    var shortLabel: String {
        switch self {
        case .anyMood: "Anything"
        case .shortRead: "Short"
        case .familiar: "Familiar"
        case .surprise: "Surprise"
        }
    }

    var systemImage: String {
        switch self {
        case .anyMood: "books.vertical"
        case .shortRead: "timer"
        case .familiar: "heart"
        case .surprise: "sparkles"
        }
    }

    var prompt: String {
        switch self {
        case .anyMood: "Three books from your shelf, narrowed down for you."
        case .shortRead: "Books you could realistically finish soon."
        case .familiar: "More of what you already know you love."
        case .surprise: "Something different from your usual shelves."
        }
    }
}

/// One suggested book and the single reason it was chosen.
struct Recommendation: Identifiable {
    let book: Book
    let reasonHeadline: String
    let reasonDetail: String
    let timeEstimate: String

    var id: Book.ID { book.id }
}

struct RecommendationSet {
    let mood: PickerMood
    let prompt: String
    let picks: [Recommendation]
    let wantToReadCount: Int
}
