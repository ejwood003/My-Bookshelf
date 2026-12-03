import Foundation
import Observation

/// Screen 3 — what am I reading? One honest number per book, kept up to date with as
/// little effort as possible, and a year's worth of finished books to show for it.
@Observable
final class ReadingProgressViewModel {
    static let pageStep = 25
    private static let recentFinishedLimit = 6

    /// Unsaved slider positions, keyed by book.
    private var draftPages: [Book.ID: Int] = [:]
    /// The book whose "How was it?" rating prompt is open.
    private(set) var finishingID: Book.ID?
    var pendingRating = 0
    /// The day the book being finished was finished. Today unless the reader says otherwise.
    var pendingFinishDate = Date.now
    var isEditingGoal = false
    var goalDraft = 20
    var showsAllFinished = false
    var deck: DeckRequest?

    @ObservationIgnored private let shelf: BookshelfViewModel

    init(shelf: BookshelfViewModel) {
        self.shelf = shelf
    }

    var readingBooks: [Book] {
        _ = shelf.revision
        return shelf.books(on: .currentlyReading)
    }

    var finishedBooks: [Book] {
        _ = shelf.revision
        return shelf.books(on: .finished)
    }

    var visibleFinishedBooks: [Book] {
        showsAllFinished ? finishedBooks : Array(finishedBooks.prefix(Self.recentFinishedLimit))
    }

    var hasMoreFinished: Bool { finishedBooks.count > Self.recentFinishedLimit }

    var goal: GoalProgress { shelf.goal }

    var readingSummary: String {
        let reading = readingBooks
        guard !reading.isEmpty else { return "Nothing open right now" }
        let pages = reading.reduce(0) { $0 + $1.pagesRemaining }
        return "\(ReadingFormat.pluralize(reading.count, "book")) open · \(ReadingFormat.pluralize(pages, "page")) left"
    }

    // MARK: Page drafts

    func draftPage(for book: Book) -> Int {
        draftPages[book.id] ?? book.currentPage
    }

    func setDraftPage(_ page: Int, for book: Book) {
        draftPages[book.id] = min(max(page, 0), book.pageCount)
    }

    func draftPercent(for book: Book) -> Int {
        guard book.pageCount > 0 else { return 0 }
        return Int((Double(draftPage(for: book)) * 100 / Double(book.pageCount)).rounded())
    }

    func hasUnsavedPage(_ book: Book) -> Bool {
        draftPage(for: book) != book.currentPage
    }

    func remainingText(for book: Book) -> String {
        guard book.pagesRemaining > 0 else { return "You're on the last page." }
        return "\(ReadingFormat.pluralize(book.pagesRemaining, "page")) left — \(ReadingFormat.duration(minutes: book.minutesRemaining))."
    }

    /// Whether the slider is on the last page, so saving it means finishing the book.
    func isAtLastPage(_ book: Book) -> Bool {
        book.pageCount > 0 && draftPage(for: book) >= book.pageCount
    }

    /// Saves the bookmark. On the last page the book isn't finished straight away: the reader is
    /// first asked how it was and when they finished it.
    func saveDraft(for book: Book) {
        guard !isAtLastPage(book) else {
            beginFinishing(book)
            return
        }
        shelf.recordPage(draftPage(for: book), for: book.id)
        draftPages[book.id] = nil
    }

    func addPages(to book: Book) {
        let page = min(draftPage(for: book) + Self.pageStep, book.pageCount)
        guard page < book.pageCount else {
            setDraftPage(page, for: book)
            beginFinishing(book)
            return
        }
        shelf.recordPage(page, for: book.id)
        draftPages[book.id] = nil
    }

    // MARK: Finishing

    func isFinishing(_ book: Book) -> Bool {
        finishingID == book.id
    }

    func beginFinishing(_ book: Book) {
        pendingRating = 0
        pendingFinishDate = .now
        finishingID = book.id
    }

    /// "Not yet": the bookmark goes back to the last saved page.
    func cancelFinishing() {
        if let finishingID { draftPages[finishingID] = nil }
        finishingID = nil
    }

    func finish(_ book: Book) {
        shelf.setStatus(.finished, for: book.id, rating: pendingRating > 0 ? pendingRating : nil, finishedOn: pendingFinishDate)
        draftPages[book.id] = nil
        finishingID = nil
    }

    /// Marks a finished book as not finished again.
    func reopen(_ book: Book) {
        shelf.reopen(book.id)
    }

    func openDeck(at book: Book) {
        deck = DeckRequest(title: ReadingStatus.finished.label, bookIDs: finishedBooks.map(\.id), startID: book.id)
    }

    // MARK: Goal

    func beginEditingGoal() {
        goalDraft = goal.targetBooks
        isEditingGoal = true
    }

    func saveGoal() {
        shelf.setGoal(goalDraft)
        isEditingGoal = false
    }
}
