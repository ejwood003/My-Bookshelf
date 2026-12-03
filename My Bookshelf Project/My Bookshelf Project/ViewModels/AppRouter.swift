import Foundation
import Observation

/// The tabs, in the order a reader moves through them: what they have, what to read,
/// what they're reading, then the people and the account.
enum AppTab: Hashable {
    case myBooks
    case choose
    case progress
    case friends
    case profile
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
    /// Set when the deck was opened from a Collection shelf, so "Remove from shelf" is offered.
    var shelfID: CollectionShelf.ID?
}
