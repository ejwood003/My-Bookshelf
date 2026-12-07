import Foundation
import Testing
#if canImport(My_Bookshelf_Project)
@testable import My_Bookshelf_Project
#else
@testable import App
#endif

// Shared fakes and helpers for the tests. Nothing here talks to the network: the view models
// are given in-memory stand-ins for the server, which is why they can be tested at all.

/// A book with only the fields a test cares about.
@MainActor
func makeBook(
    _ id: String = "b1",
    status: ReadingStatus = .wantToRead,
    pages: Int = 200,
    page: Int = 0,
    position: Int? = nil,
    rating: Int? = nil
) -> Book {
    Book(
        id: id, title: "Title \(id)", author: "Author", genre: "Fiction",
        pageCount: pages, status: status, currentPage: page, blurb: "", moods: [],
        coverPalette: .clay, coverImageURL: nil,
        dateAdded: Date(timeIntervalSince1970: 1_700_000_000),
        dateStarted: nil, dateFinished: nil, rating: rating,
        lastSkippedAt: nil, pageBeforeFinishing: nil, position: position
    )
}

struct FakeFailure: LocalizedError {
    var errorDescription: String? { "The server said no." }
}

/// Stands in for the server's books, shelves and goal. Records every request in `calls`, and
/// fails any request whose name starts with a prefix in `failing`.
@MainActor
final class FakeRemote: BookshelfRemote {
    var stored = Bookshelf.empty()
    var calls: [String] = []
    var inserted: [[Book]] = []
    var failing: Set<String> = []
    var fetchFails = false

    private func record(_ name: String) throws {
        calls.append(name)
        if failing.contains(where: { name.hasPrefix($0) }) { throw FakeFailure() }
    }

    func fetch() async throws -> Bookshelf {
        calls.append("fetch")
        if fetchFails { throw RemoteFailure.offline }
        return stored
    }

    func insert(_ books: [Book], ignoringDuplicates: Bool) async throws {
        try record("insert:" + books.map(\.id).joined(separator: ",") + (ignoringDuplicates ? ":ignoring" : ""))
        inserted.append(books)
    }

    func update(_ book: Book) async throws { try record("update:\(book.id)") }
    func delete(bookIDs: [Book.ID]) async throws { try record("delete:" + bookIDs.sorted().joined(separator: ",")) }
    func setBookOrder(_ bookIDs: [Book.ID]) async throws { try record("bookOrder:" + bookIDs.joined(separator: ",")) }
    func insert(_ shelf: CollectionShelf, position: Int) async throws { try record("insertShelf:\(shelf.name):\(position)") }
    func rename(shelfID: CollectionShelf.ID, to name: String) async throws { try record("rename:\(name)") }
    func deleteShelf(_ shelfID: CollectionShelf.ID) async throws { try record("deleteShelf:\(shelfID)") }
    func setShelfOrder(_ shelfIDs: [CollectionShelf.ID]) async throws { try record("shelfOrder:" + shelfIDs.joined(separator: ",")) }
    func setShelfBooks(_ bookIDs: [Book.ID], shelfID: CollectionShelf.ID) async throws {
        try record("shelfBooks:" + bookIDs.joined(separator: ","))
    }
    func setGoal(_ goal: ReadingGoal) async throws { try record("goal:\(goal.targetBooks)") }

    /// How many recorded requests start with `prefix`.
    func count(_ prefix: String) -> Int { calls.filter { $0.hasPrefix(prefix) }.count }
}

/// A shelf backed by a `FakeRemote` and already holding `books`, with the request log cleared.
@MainActor
func makeShelf(
    books: [Book] = [],
    shelves: [CollectionShelf] = [],
    remote: FakeRemote? = nil
) async -> (shelf: BookshelfViewModel, remote: FakeRemote) {
    let remote = remote ?? FakeRemote()
    var stored = Bookshelf.empty()
    stored.books = books
    stored.collections = shelves
    remote.stored = stored

    let shelf = BookshelfViewModel(remote: remote, cache: nil)
    await shelf.load(for: "test-user")
    remote.calls = []
    return (shelf, remote)
}

/// Gives queued background work (a button's request to the "server") a chance to finish.
@MainActor
func settle() async {
    for _ in 0..<30 { await Task.yield() }
}

/// Stands in for the server's friendships.
@MainActor
final class FakeSocial: SocialService {
    var current = Connections()
    var searchable: [Reader] = []
    var shelvesByUser: [String: ReaderShelves] = [:]
    var calls: [String] = []
    var failing: Set<String> = []
    var searches: [String] = []
    var failingConnections = false
    var failingSearch = false

    private func record(_ name: String) throws {
        calls.append(name)
        if failing.contains(where: { name.hasPrefix($0) }) { throw FakeFailure() }
    }

    func connections() async throws -> Connections {
        calls.append("connections")
        if failingConnections { throw FakeFailure() }
        return current
    }

    func search(prefix: String) async throws -> [Reader] {
        searches.append(prefix)
        if failingSearch { throw FakeFailure() }
        return searchable.filter { $0.username.hasPrefix(prefix) }
    }

    func sendRequest(to reader: Reader) async throws { try record("send:\(reader.username)") }
    func cancelRequest(to reader: Reader) async throws { try record("cancel:\(reader.username)") }
    func accept(_ reader: Reader) async throws { try record("accept:\(reader.username)") }
    func decline(_ reader: Reader) async throws { try record("decline:\(reader.username)") }
    func unfriend(_ reader: Reader) async throws { try record("unfriend:\(reader.username)") }

    func shelves(of reader: Reader) async throws -> ReaderShelves {
        shelvesByUser[reader.userID] ?? ReaderShelves(books: [], collections: [])
    }
}

@MainActor
func makeReader(_ username: String, isPublic: Bool = false) -> Reader {
    Reader(userID: "id-\(username)", username: username, isPublic: isPublic)
}

/// A sign-in service that can be told to fail.
@MainActor
final class FakeAuth: AuthService {
    var profile = AccountProfile(userID: "u1", username: "reader", email: "reader@example.com", isPublic: false, firstRunDone: true)
    var restored: AccountProfile?
    var takenUsernames: Set<String> = ["taken"]
    var signInFailure: AuthFailure?
    var markDoneFailure: AuthFailure?
    var publicFailure: AuthFailure?
    var deleteFailure: AuthFailure?
    var passwordFailure: AuthFailure?
    var lastPasswordChange: (current: String, new: String)?
    var calls: [String] = []

    func restoreSession() async -> AccountProfile? { restored }

    func usernameAvailable(_ username: String) async throws(AuthFailure) -> Bool {
        !takenUsernames.contains(SignUpRules.normalizedUsername(username))
    }

    func signUp(username: String, email: String, password: String) async throws(AuthFailure) -> AccountProfile {
        calls.append("signUp")
        return AccountProfile(
            userID: "u-new", username: SignUpRules.normalizedUsername(username),
            email: email, isPublic: false, firstRunDone: false
        )
    }

    func signIn(email: String, password: String) async throws(AuthFailure) -> AccountProfile {
        calls.append("signIn")
        if let signInFailure { throw signInFailure }
        return profile
    }

    func signOut() async { calls.append("signOut") }

    func setPublic(_ isPublic: Bool) async throws(AuthFailure) {
        if let publicFailure { throw publicFailure }
    }

    func markFirstRunDone() async throws(AuthFailure) {
        calls.append("markFirstRunDone")
        if let markDoneFailure { throw markDoneFailure }
    }

    func changePassword(current: String, new: String) async throws(AuthFailure) {
        calls.append("changePassword")
        if let passwordFailure { throw passwordFailure }
        lastPasswordChange = (current, new)
    }

    func deleteAccount(password: String) async throws(AuthFailure) {
        calls.append("deleteAccount")
        if let deleteFailure { throw deleteFailure }
    }
}
