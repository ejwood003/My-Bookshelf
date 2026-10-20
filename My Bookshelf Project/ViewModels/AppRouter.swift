import Foundation
import Observation

/// The three tabs, in the order a reader moves through them: what they have,
/// what to read, what they're reading.
enum AppTab: Hashable {
    case myBooks
    case choose
    case progress
}

/// Lets one screen send the reader to another, e.g. "I'll read this" opening Progress.
@Observable
final class AppRouter {
    var selectedTab: AppTab = .myBooks
}

/// Which books the flip-card deck pages through, and where it starts.
struct DeckRequest: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let bookIDs: [Book.ID]
    let startID: Book.ID
}
