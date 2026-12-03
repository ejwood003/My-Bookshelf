import Foundation

/// The reader's collection as kept on the server. `BookshelfViewModel` changes its own copy
/// first so the screens stay quick, then sends the same change here.
///
/// Every method is one small request, so a failure names exactly which change didn't save.
protocol BookshelfRemote {
    /// Everything the signed-in reader owns: books, Collection shelves (with their books in
    /// order) and the yearly goal.
    func fetch() async throws -> Bookshelf

    /// Adds new books. With `ignoringDuplicates`, books the server already has are left alone,
    /// which makes loading the sample shelf safe to retry.
    func insert(_ books: [Book], ignoringDuplicates: Bool) async throws
    func update(_ book: Book) async throws
    func delete(bookIDs: [Book.ID]) async throws
    /// Gives these books the places 0, 1, 2… in this order. Used when the reader drags books
    /// into a new order on a Queue shelf.
    func setBookOrder(_ bookIDs: [Book.ID]) async throws

    func insert(_ shelf: CollectionShelf, position: Int) async throws
    func rename(shelfID: CollectionShelf.ID, to name: String) async throws
    func deleteShelf(_ shelfID: CollectionShelf.ID) async throws
    /// Puts the Collection shelves in this order.
    func setShelfOrder(_ shelfIDs: [CollectionShelf.ID]) async throws
    /// Makes the shelf hold exactly these books, in this order.
    func setShelfBooks(_ bookIDs: [Book.ID], shelfID: CollectionShelf.ID) async throws

    func setGoal(_ goal: ReadingGoal) async throws
}

/// Why a request to the server didn't go through, in words the reader sees.
enum RemoteFailure: LocalizedError {
    case offline
    case notSignedIn
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .offline: "You're offline."
        case .notSignedIn: "You're signed out."
        case .rejected(let message): message
        }
    }
}
