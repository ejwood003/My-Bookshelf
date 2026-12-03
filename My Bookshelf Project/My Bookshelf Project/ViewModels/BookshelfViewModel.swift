import Foundation
import Observation

/// Holds the one collection every screen reads from. Every change goes through here, so the
/// screens can never show different versions of the same shelf.
///
/// The collection lives on the server. A change shows on screen straight away and is sent to the
/// server in the background, one request at a time and in order. If the server refuses a change
/// (or can't be reached), the shelf goes back to the last version the server confirmed and the
/// reader is told.
@Observable
final class BookshelfViewModel {
    private(set) var bookshelf: Bookshelf
    /// Bumps every time a book lands on the Finished shelf, so the UI can celebrate.
    private(set) var celebrationCount = 0
    /// Bumps on every change, so screens with derived data know when to rebuild it.
    private(set) var revision = 0
    /// The last change the server refused, shown for a few seconds.
    private(set) var saveError: String?
    /// True while the shelf is being fetched after signing in.
    private(set) var isLoading = false
    /// Why the shelf couldn't be fetched, when there is no saved copy to fall back on.
    private(set) var loadError: String?
    /// True when the server couldn't be reached and the screens show the copy saved on this phone.
    private(set) var isShowingSavedCopy = false

    @ObservationIgnored private let remote: BookshelfRemote?
    @ObservationIgnored private let makeCache: ((String) -> BookshelfRepository)?
    @ObservationIgnored private let calendar: Calendar

    /// This phone's copy of the signed-in reader's shelf, for reading when offline.
    @ObservationIgnored private var cache: BookshelfRepository?
    @ObservationIgnored private var userID: String?
    /// The last version of the shelf the server is known to have.
    @ObservationIgnored private var confirmed: Bookshelf
    @ObservationIgnored private var pendingWrites: [PendingWrite] = []
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    /// Bumps when the account changes, so answers to old requests are ignored.
    @ObservationIgnored private var generation = 0

    private typealias RemoteWrite = (BookshelfRemote) async throws -> Void

    private struct PendingWrite {
        let send: RemoteWrite
        /// What the shelf looks like once this write has gone through.
        let result: Bookshelf
    }

    /// With no `remote` the shelf lives in memory only (previews, and the app without a backend).
    init(
        remote: BookshelfRemote? = nil,
        cache: ((String) -> BookshelfRepository)? = nil,
        calendar: Calendar = .current
    ) {
        self.remote = remote
        self.makeCache = cache
        self.calendar = calendar

        let empty = Bookshelf.empty(calendar: calendar)
        bookshelf = empty
        confirmed = empty
    }

    // MARK: Signing in and out

    /// Fetches the signed-in reader's shelf. Falls back to the copy saved on this phone when the
    /// server can't be reached.
    func load(for userID: String) async {
        resetForAccount(userID)
        guard let remote else { return }

        isLoading = true
        defer { isLoading = false }
        let startedFor = generation

        do {
            var fetched = try await remote.fetch()
            guard startedFor == generation else { return }

            // A new year starts a new goal, keeping last year's target.
            let currentYear = calendar.component(.year, from: .now)
            let goalIsStale = fetched.goal.year != currentYear
            if goalIsStale { fetched.goal.year = currentYear }

            bookshelf = fetched
            confirmed = fetched
            revision += 1
            loadError = nil
            isShowingSavedCopy = false
            try? cache?.save(fetched)

            if goalIsStale {
                let goal = fetched.goal
                didChange { try await $0.setGoal(goal) }
            }
        } catch {
            guard startedFor == generation else { return }
            if let saved = cache?.load() {
                bookshelf = saved
                confirmed = saved
                revision += 1
                loadError = nil
                isShowingSavedCopy = true
            } else {
                loadError = "Couldn't load your shelf. \(error.localizedDescription)"
            }
        }
    }

    /// The "Try again" button on the offline and load-failed notices.
    func retryLoad() async {
        guard let userID, !isLoading else { return }
        await load(for: userID)
    }

    /// Waits until every change made so far has reached the server. Signing out waits for this
    /// so a change made a moment ago isn't lost.
    func waitForPendingWrites() async {
        await syncTask?.value
    }

    /// Signing out clears this device's copy of the shelves, including the saved offline copy.
    func clearLocalShelf() {
        cache?.erase()
        resetForAccount(nil)
        let empty = Bookshelf.empty(calendar: calendar)
        bookshelf = empty
        confirmed = empty
        revision += 1
    }

    private func resetForAccount(_ newUserID: String?) {
        generation += 1
        pendingWrites = []
        syncTask = nil
        saveError = nil
        loadError = nil
        isShowingSavedCopy = false
        userID = newUserID
        cache = newUserID.flatMap { makeCache?($0) }
    }

    // MARK: Reading the shelf

    var books: [Book] { bookshelf.books }

    var summary: CollectionSummary { bookshelf.summary }

    var goal: GoalProgress { bookshelf.goalProgress(calendar: calendar) }

    func book(withID id: Book.ID) -> Book? {
        bookshelf.books.first { $0.id == id }
    }

    /// The books on one shelf, in the reader's own order (see `moveBook(_:before:inStatus:)`),
    /// and most relevant first for any they haven't placed. The Progress screen reads this too.
    func books(on status: ReadingStatus) -> [Book] {
        bookshelf.books.filter { $0.status == status }.sorted { Book.isOrderedBefore($0, $1) }
    }

    // MARK: Changing the shelf

    @discardableResult
    /// Adds a book. On Want to Read and Currently Reading it goes to the front of the shelf. On
    /// Finished it falls into place by the day it was finished.
    func addBook(_ draft: NewBookDraft) throws(BookValidationError) -> Book {
        let clean = try draft.validated()
        let pageCount = clean.pageCount ?? Book.defaultPageCount

        var book = Book(
            id: Book.makeID(),
            title: clean.title,
            author: clean.author,
            genre: clean.genre,
            pageCount: pageCount,
            status: clean.status,
            currentPage: 0,
            blurb: clean.blurb,
            moods: clean.moods,
            coverPalette: CoverPalette.forTitle(clean.title),
            coverImageURL: clean.coverImageURL,
            dateAdded: today,
            dateStarted: nil,
            dateFinished: nil,
            rating: nil,
            lastSkippedAt: nil,
            pageBeforeFinishing: nil
        )
        book.move(
            to: clean.status,
            finishedOn: clean.dateFinished.map { calendar.startOfDay(for: $0) },
            today: today
        )

        bookshelf.books.append(book)
        let added = book
        didChange { try await $0.insert([added], ignoringDuplicates: false) }
        if added.status != .finished {
            placeFirst(added.id, on: added.status)
        }
        return book
    }

    func recordPage(_ page: Int, for id: Book.ID) {
        updateBook(id) { $0.recordPage(page, today: today) }
    }

    /// `finishedOn` is the day the book was finished, when it isn't today.
    func setStatus(_ status: ReadingStatus, for id: Book.ID, rating: Int? = nil, finishedOn: Date? = nil) {
        let day = finishedOn.map { calendar.startOfDay(for: $0) }
        updateBook(id) { $0.move(to: status, rating: rating, finishedOn: day, today: today) }
    }

    /// Changes the day a finished book was finished. This is what the Finished shelf is ordered
    /// by until the reader arranges it by hand.
    func setDateFinished(_ date: Date, for id: Book.ID) {
        let day = min(calendar.startOfDay(for: date), today)
        guard let book = book(withID: id), book.status == .finished, book.dateFinished != day else { return }
        updateBook(id) { $0.setDateFinished(day, today: today) }
    }

    /// Takes a book off the Finished shelf without losing the reader's place in it.
    func reopen(_ id: Book.ID) {
        updateBook(id) { $0.reopen(today: today) }
    }

    /// The checklist action: finished books are reopened, anything else is marked finished.
    func toggleFinished(_ id: Book.ID) {
        guard let book = book(withID: id) else { return }
        if book.status == .finished {
            reopen(id)
        } else {
            setStatus(.finished, for: id)
        }
    }

    /// A rating can only be given to a finished book.
    func rate(_ id: Book.ID, stars: Int) {
        guard book(withID: id)?.status == .finished else { return }
        updateBook(id) { $0.rating = min(max(stars, 1), 5) }
    }

    /// Saves the reader's review, or deletes it when `text` is empty. Only finished books can be reviewed.
    func setReview(_ text: String, for id: Book.ID) throws(ReviewError) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count <= Book.maxReviewLength else { throw .tooLong }
        guard book(withID: id)?.status == .finished else { throw .notFinished }
        updateBook(id) { $0.review = clean.isEmpty ? nil : clean }
    }

    /// "Save for later" — stops suggesting the book for a while.
    func skipForNow(_ id: Book.ID) {
        updateBook(id) { $0.lastSkippedAt = .now }
    }

    func setGoal(_ targetBooks: Int) {
        bookshelf.goal.targetBooks = min(max(targetBooks, ReadingGoal.allowedTargets.lowerBound), ReadingGoal.allowedTargets.upperBound)
        let goal = bookshelf.goal
        didChange { try await $0.setGoal(goal) }
    }

    /// Deletes a book from the account, along with its shelf tags, rating and review.
    func removeBook(_ id: Book.ID) {
        removeBooks([id])
    }

    /// Deletes several books at once.
    func removeBooks(_ ids: Set<Book.ID>) {
        guard !ids.isEmpty else { return }
        bookshelf.books.removeAll { ids.contains($0.id) }
        for index in bookshelf.collections.indices {
            bookshelf.collections[index].bookIDs.removeAll { ids.contains($0) }
        }
        // The server removes the books' shelf entries along with the books.
        let removed = Array(ids)
        didChange { try await $0.delete(bookIDs: removed) }
    }

    // MARK: Arranging the Queue shelves

    /// Drag to reorder on a Queue shelf: puts `bookID` just before `targetID`, or at the end when
    /// `targetID` is nil. Every book on the shelf is given a place, so the order stays put even as
    /// books are added or read.
    func moveBook(_ bookID: Book.ID, before targetID: Book.ID?, inStatus status: ReadingStatus) {
        guard bookID != targetID else { return }
        var ids = books(on: status).map(\.id)
        guard let from = ids.firstIndex(of: bookID) else { return }
        ids.remove(at: from)
        if let targetID, let to = ids.firstIndex(of: targetID) {
            ids.insert(bookID, at: to)
        } else {
            ids.append(bookID)
        }
        setOrder(ids, on: status)
    }

    /// The drag handles on the "Reorder books" sheet.
    func moveBooks(inStatus status: ReadingStatus, fromOffsets source: IndexSet, toOffset destination: Int) {
        let current = books(on: status).map(\.id)
        setOrder(Self.reordered(current, from: source, to: destination), on: status)
    }

    /// Puts a book at the front of a Queue shelf. Books the reader has already placed move back one
    /// place each; the rest keep following them in the usual order.
    private func placeFirst(_ id: Book.ID, on status: ReadingStatus) {
        let placed = books(on: status).filter { $0.position != nil && $0.id != id }.map(\.id)
        setOrder([id] + placed, on: status)
    }

    private func setOrder(_ ids: [Book.ID], on status: ReadingStatus) {
        var changed = false
        for (position, id) in ids.enumerated() {
            guard let index = bookshelf.books.firstIndex(where: { $0.id == id }),
                  bookshelf.books[index].position != position else { continue }
            bookshelf.books[index].position = position
            changed = true
        }
        guard changed else { return }
        didChange { try await $0.setBookOrder(ids) }
    }

    // MARK: Collection shelves

    var collections: [CollectionShelf] { bookshelf.collections }

    func collection(withID id: CollectionShelf.ID) -> CollectionShelf? {
        bookshelf.collections.first { $0.id == id }
    }

    /// The books on a Collection shelf, in the reader's order. A book stays on its shelves
    /// whatever its reading status is.
    func books(on shelf: CollectionShelf) -> [Book] {
        shelf.bookIDs.compactMap { book(withID: $0) }
    }

    /// Which Collection shelves a book is on.
    func collectionIDs(containing bookID: Book.ID) -> Set<CollectionShelf.ID> {
        Set(bookshelf.collections.filter { $0.bookIDs.contains(bookID) }.map(\.id))
    }

    @discardableResult
    func createCollection(named name: String) throws(CollectionError) -> CollectionShelf {
        let clean = try validatedShelfName(name, excluding: nil)
        guard bookshelf.collections.count < CollectionShelf.maxShelves else { throw .tooManyShelves }

        let shelf = CollectionShelf(id: CollectionShelf.makeID(), name: clean, bookIDs: [])
        let position = bookshelf.collections.count
        bookshelf.collections.append(shelf)
        didChange { try await $0.insert(shelf, position: position) }
        return shelf
    }

    func renameCollection(_ id: CollectionShelf.ID, to name: String) throws(CollectionError) {
        let clean = try validatedShelfName(name, excluding: id)
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == id }) else { return }
        bookshelf.collections[index].name = clean
        didChange { try await $0.rename(shelfID: id, to: clean) }
    }

    /// Deletes the shelf only. The books on it stay in the collection.
    func deleteCollection(_ id: CollectionShelf.ID) {
        bookshelf.collections.removeAll { $0.id == id }
        didChange { try await $0.deleteShelf(id) }
    }

    /// Puts a finished book on a shelf, or takes it off. Only finished books can be added.
    func setBook(_ bookID: Book.ID, onShelf shelfID: CollectionShelf.ID, to isOn: Bool) {
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == shelfID }) else { return }

        if isOn {
            guard book(withID: bookID)?.status == .finished,
                  !bookshelf.collections[index].bookIDs.contains(bookID) else { return }
            bookshelf.collections[index].bookIDs.append(bookID)
        } else {
            bookshelf.collections[index].bookIDs.removeAll { $0 == bookID }
        }
        didChangeShelf(at: index)
    }

    /// Adds books to the end of a Collection shelf. Only finished books can be on a shelf, so any
    /// that aren't are marked finished first. Books already on the shelf are skipped. Returns how
    /// many books were added and how many of those had to be marked finished.
    @discardableResult
    func addBooks(_ ids: [Book.ID], toShelf shelfID: CollectionShelf.ID) -> (added: Int, markedFinished: Int) {
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == shelfID }) else { return (0, 0) }

        var added: [Book.ID] = []
        var markedFinished = 0
        for id in ids {
            guard let book = book(withID: id),
                  !bookshelf.collections[index].bookIDs.contains(id),
                  !added.contains(id) else { continue }
            if book.status != .finished {
                setStatus(.finished, for: id)
                markedFinished += 1
            }
            added.append(id)
        }
        guard !added.isEmpty else { return (0, 0) }

        bookshelf.collections[index].bookIDs.append(contentsOf: added)
        didChangeShelf(at: index)
        return (added.count, markedFinished)
    }

    /// Takes books off one shelf without deleting them.
    func removeBooks(_ ids: Set<Book.ID>, fromShelf shelfID: CollectionShelf.ID) {
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == shelfID }) else { return }
        bookshelf.collections[index].bookIDs.removeAll { ids.contains($0) }
        didChangeShelf(at: index)
    }

    /// Drag to reorder: puts `bookID` just before `targetID`, or at the end when `targetID` is nil.
    func moveBook(_ bookID: Book.ID, before targetID: Book.ID?, onShelf shelfID: CollectionShelf.ID) {
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == shelfID }),
              bookID != targetID else { return }

        var ids = bookshelf.collections[index].bookIDs
        guard let from = ids.firstIndex(of: bookID) else { return }
        ids.remove(at: from)
        if let targetID, let to = ids.firstIndex(of: targetID) {
            ids.insert(bookID, at: to)
        } else {
            ids.append(bookID)
        }

        guard ids != bookshelf.collections[index].bookIDs else { return }
        bookshelf.collections[index].bookIDs = ids
        didChangeShelf(at: index)
    }

    /// Whether a shelf can move one place up (`direction` -1) or down (+1).
    func canMoveCollection(_ id: CollectionShelf.ID, by direction: Int) -> Bool {
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == id }) else { return false }
        return bookshelf.collections.indices.contains(index + direction)
    }

    /// Moves a shelf one place up (-1) or down (+1) in the Collection.
    func moveCollection(_ id: CollectionShelf.ID, by direction: Int) {
        guard canMoveCollection(id, by: direction),
              let index = bookshelf.collections.firstIndex(where: { $0.id == id }) else { return }
        bookshelf.collections.swapAt(index, index + direction)
        didChangeShelfOrder()
    }

    /// The drag handles on the "Reorder shelves" sheet.
    func moveCollections(fromOffsets source: IndexSet, toOffset destination: Int) {
        let reordered = Self.reordered(bookshelf.collections, from: source, to: destination)
        guard reordered.map(\.id) != bookshelf.collections.map(\.id) else { return }
        bookshelf.collections = reordered
        didChangeShelfOrder()
    }

    /// The drag handles on the "Reorder books" sheet.
    func moveBooks(onShelf shelfID: CollectionShelf.ID, fromOffsets source: IndexSet, toOffset destination: Int) {
        guard let index = bookshelf.collections.firstIndex(where: { $0.id == shelfID }) else { return }
        let reordered = Self.reordered(bookshelf.collections[index].bookIDs, from: source, to: destination)
        guard reordered != bookshelf.collections[index].bookIDs else { return }
        bookshelf.collections[index].bookIDs = reordered
        didChangeShelf(at: index)
    }

    /// `items` with the ones at `source` taken out and put back in front of position `destination`
    /// (counted before anything is removed), the way a drag in a list reports it.
    private static func reordered<T>(_ items: [T], from source: IndexSet, to destination: Int) -> [T] {
        let moving = source.map { items[$0] }
        var rest = items
        for index in source.reversed() { rest.remove(at: index) }
        let insertAt = destination - source.filter { $0 < destination }.count
        rest.insert(contentsOf: moving, at: min(max(insertAt, 0), rest.count))
        return rest
    }

    private func validatedShelfName(_ name: String, excluding id: CollectionShelf.ID?) throws(CollectionError) -> String {
        let clean = CollectionShelf.cleaned(name)
        guard !clean.isEmpty else { throw .emptyName }
        guard clean.count <= CollectionShelf.maxNameLength else { throw .nameTooLong }
        let taken = bookshelf.collections.contains {
            $0.id != id && $0.name.localizedCaseInsensitiveCompare(clean) == .orderedSame
        }
        guard !taken else { throw .duplicateName }
        return clean
    }

    // MARK: Starting a new account

    /// "Start with a sample shelf": the 21 books everyone starts with, and no Collection shelves.
    /// All 21 go to the server in one request, so it either happens completely or not at all.
    /// Safe to call again after a failure.
    func startWithSampleShelf() async throws {
        let books = SeedData.makeBookshelf(calendar: calendar).books
        if let remote {
            try await remote.insert(books, ignoringDuplicates: true)
        }
        bookshelf.books = books
        bookshelf.collections = []
        confirmed = bookshelf
        revision += 1
        try? cache?.save(bookshelf)
    }

    // MARK: Demo data (previews, and the app when no backend is configured)

    /// Fills the shelf with the sample books on this phone only.
    func fillWithSampleBooks() {
        bookshelf.books = SeedData.makeBookshelf(calendar: calendar).books
        bookshelf.collections = []
        didChange()
    }

    /// What a returning demo reader finds: the sample shelf, plus a couple of Collection shelves
    /// and reviews so every screen has something on it.
    func loadDemoAccount() {
        fillWithSampleBooks()
        bookshelf.collections = DemoAccount.shelves.map { shelf in
            CollectionShelf(id: CollectionShelf.makeID(), name: shelf.name, bookIDs: shelf.bookIDs)
        }
        for (id, text) in DemoAccount.reviews {
            if let index = bookshelf.books.firstIndex(where: { $0.id == id }) {
                bookshelf.books[index].review = text
            }
        }
        didChange()
    }

    // MARK: Helpers

    private var today: Date {
        calendar.startOfDay(for: .now)
    }

    private func updateBook(_ id: Book.ID, _ change: (inout Book) -> Void) {
        guard let index = bookshelf.books.firstIndex(where: { $0.id == id }) else { return }

        let oldStatus = bookshelf.books[index].status
        change(&bookshelf.books[index])
        let newStatus = bookshelf.books[index].status
        if oldStatus != .finished && newStatus == .finished {
            celebrationCount += 1
        }
        let updated = bookshelf.books[index]
        didChange { try await $0.update(updated) }

        // A book that starts being read, from anywhere in the app, goes to the front of the shelf.
        if oldStatus != .currentlyReading && newStatus == .currentlyReading {
            placeFirst(id, on: .currentlyReading)
        }
    }

    /// A shelf's books changed (added, removed or reordered): send the whole new order.
    private func didChangeShelf(at index: Int) {
        let shelf = bookshelf.collections[index]
        didChange { try await $0.setShelfBooks(shelf.bookIDs, shelfID: shelf.id) }
    }

    /// The shelves were put in a new order: send the whole new order.
    private func didChangeShelfOrder() {
        let order = bookshelf.collections.map(\.id)
        didChange { try await $0.setShelfOrder(order) }
    }

    // MARK: Sending changes to the server

    /// Call after every change to `bookshelf`. The screens update at once; `write` is queued and
    /// sent in order.
    private func didChange(_ write: RemoteWrite? = nil) {
        revision += 1
        guard remote != nil else {
            confirmed = bookshelf
            return
        }
        guard let write else { return }
        pendingWrites.append(PendingWrite(send: write, result: bookshelf))
        startSyncing()
    }

    private func startSyncing() {
        guard syncTask == nil, let remote else { return }
        let startedFor = generation

        syncTask = Task { [self] in
            while startedFor == generation, !pendingWrites.isEmpty {
                let write = pendingWrites.removeFirst()
                do {
                    try await write.send(remote)
                    guard startedFor == generation else { return }
                    confirmed = write.result
                } catch {
                    guard startedFor == generation else { return }
                    // Later changes were built on this one, so they are dropped with it.
                    pendingWrites = []
                    rollBack(because: error)
                }
            }

            guard startedFor == generation else { return }
            syncTask = nil
            try? cache?.save(confirmed)
        }
    }

    /// Puts the shelf back to what the server last confirmed and says so.
    private func rollBack(because error: Error) {
        bookshelf = confirmed
        revision += 1

        let reason = error.localizedDescription
        let message = "That change didn't save, so it was undone. \(reason)"
        saveError = message
        Task { [self] in
            try? await Task.sleep(for: .seconds(6))
            if saveError == message { saveError = nil }
        }
    }
}

extension BookshelfViewModel {
    /// A shelf filled with the sample books and kept in memory only, for previews.
    static func preview() -> BookshelfViewModel {
        let shelf = BookshelfViewModel()
        shelf.fillWithSampleBooks()
        return shelf
    }
}
