import Foundation
import Observation

/// Holds the one collection every screen reads from. Every change goes through here and is
/// saved straight away, so the screens can never show different versions of the same shelf.
@Observable
final class BookshelfViewModel {
    private(set) var bookshelf: Bookshelf
    /// Bumps every time a book lands on the Finished shelf, so the UI can celebrate.
    private(set) var celebrationCount = 0
    /// Bumps on every change, so screens with derived data know when to rebuild it.
    private(set) var revision = 0
    private(set) var saveError: String?

    @ObservationIgnored private let repository: BookshelfRepository
    @ObservationIgnored private let calendar: Calendar

    init(repository: BookshelfRepository = JSONFileBookshelfRepository(), calendar: Calendar = .current) {
        self.repository = repository
        self.calendar = calendar

        let currentYear = calendar.component(.year, from: .now)
        if var stored = repository.load() {
            // A new year starts a new goal, keeping last year's target.
            if stored.goal.year != currentYear {
                stored.goal.year = currentYear
            }
            bookshelf = stored
        } else {
            bookshelf = SeedData.makeBookshelf(calendar: calendar)
            persist()
        }
    }

    // MARK: Reading the shelf

    var books: [Book] { bookshelf.books }

    var summary: CollectionSummary { bookshelf.summary }

    var goal: GoalProgress { bookshelf.goalProgress(calendar: calendar) }

    func book(withID id: Book.ID) -> Book? {
        bookshelf.books.first { $0.id == id }
    }

    /// The books on one shelf, most relevant first.
    func books(on status: ReadingStatus) -> [Book] {
        bookshelf.books.filter { $0.status == status }.sorted { Book.isMoreRelevant($0, $1) }
    }

    // MARK: Changing the shelf

    @discardableResult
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
        book.move(to: clean.status, today: today)

        bookshelf.books.append(book)
        didChange()
        return book
    }

    func recordPage(_ page: Int, for id: Book.ID) {
        updateBook(id) { $0.recordPage(page, today: today) }
    }

    func setStatus(_ status: ReadingStatus, for id: Book.ID, rating: Int? = nil) {
        updateBook(id) { $0.move(to: status, rating: rating, today: today) }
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

    func rate(_ id: Book.ID, stars: Int) {
        updateBook(id) { $0.rating = min(max(stars, 1), 5) }
    }

    /// "Save for later" — stops suggesting the book for a while.
    func skipForNow(_ id: Book.ID) {
        updateBook(id) { $0.lastSkippedAt = .now }
    }

    func setGoal(_ targetBooks: Int) {
        bookshelf.goal.targetBooks = min(max(targetBooks, ReadingGoal.allowedTargets.lowerBound), ReadingGoal.allowedTargets.upperBound)
        didChange()
    }

    func removeBook(_ id: Book.ID) {
        bookshelf.books.removeAll { $0.id == id }
        didChange()
    }

    /// Throws away the reader's changes and restores the collection everyone starts with.
    func resetToSampleShelf() {
        bookshelf = SeedData.makeBookshelf(calendar: calendar)
        didChange()
    }

    // MARK: Helpers

    private var today: Date {
        calendar.startOfDay(for: .now)
    }

    private func updateBook(_ id: Book.ID, _ change: (inout Book) -> Void) {
        guard let index = bookshelf.books.firstIndex(where: { $0.id == id }) else { return }

        let wasFinished = bookshelf.books[index].status == .finished
        change(&bookshelf.books[index])
        if !wasFinished && bookshelf.books[index].status == .finished {
            celebrationCount += 1
        }
        didChange()
    }

    private func didChange() {
        revision += 1
        persist()
    }

    private func persist() {
        do {
            try repository.save(bookshelf)
            saveError = nil
        } catch {
            saveError = "That change didn't save. It will be lost when the app closes."
        }
    }
}

extension BookshelfViewModel {
    /// A shelf backed by memory only, for previews.
    static func preview() -> BookshelfViewModel {
        BookshelfViewModel(repository: InMemoryBookshelfRepository())
    }
}
