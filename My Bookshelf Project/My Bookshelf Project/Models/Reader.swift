import Foundation

/// Another person using the app, as the Friends tab sees them. Only the username and whether the
/// account is public are ever shown; email addresses never leave the account. Their shelves are
/// fetched separately, only when someone opens them (see `ReaderShelves`).
struct Reader: Identifiable, Hashable {
    /// The account's id on the server. Usernames can't change, but this is what requests are sent to.
    let userID: String
    let username: String
    var isPublic: Bool

    var id: String { username }

    /// The letter on their avatar.
    var initial: String {
        username.first.map { String($0).uppercased() } ?? "?"
    }

    var accessLabel: String {
        isPublic ? "Public" : "Private"
    }
}

/// What a reader keeps on their shelves, as someone else sees it: read-only.
struct ReaderShelves {
    var books: [Book]
    /// Their Collection shelves with the books on them, in the order they arranged them.
    var collections: [CollectionShelf]

    func book(withID id: Book.ID) -> Book? {
        books.first { $0.id == id }
    }

    func books(on shelf: CollectionShelf) -> [Book] {
        shelf.bookIDs.compactMap(book(withID:))
    }
}

/// How the signed-in reader and another reader are connected.
enum Relationship: Equatable {
    case none
    case friend
    /// They asked to be friends and it's the reader's turn to answer.
    case incomingRequest
    /// The reader asked and is waiting.
    case outgoingRequest
}
