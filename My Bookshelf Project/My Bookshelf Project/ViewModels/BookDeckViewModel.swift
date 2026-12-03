import Foundation
import Observation

/// One book up close, as a card that flips between its cover and its overview, with
/// next and previous to page through the rest of the shelf it came from.
@Observable
final class BookDeckViewModel {
    enum Direction {
        case forward
        case backward
    }

    let title: String
    private(set) var bookIDs: [Book.ID]
    private(set) var index: Int
    private(set) var isFlipped = false
    private(set) var direction: Direction = .forward
    /// The book waiting on "Delete from my books" to be confirmed.
    var booksPendingDeletion: [Book] = []
    var bookAddingToShelf: Book?
    var bookBeingReviewed: Book?
    /// The Collection shelf the deck was opened from, if any.
    let shelfID: CollectionShelf.ID?

    @ObservationIgnored private let shelf: BookshelfViewModel

    init(shelf: BookshelfViewModel, request: DeckRequest) {
        self.shelf = shelf
        shelfID = request.shelfID
        title = request.title
        bookIDs = request.bookIDs
        index = request.bookIDs.firstIndex(of: request.startID) ?? 0
    }

    var currentBook: Book? {
        _ = shelf.revision
        return bookIDs.indices.contains(index) ? shelf.book(withID: bookIDs[index]) : nil
    }

    var positionText: String {
        "\(index + 1) of \(bookIDs.count)"
    }

    var canGoBack: Bool { index > 0 }

    var canGoForward: Bool { index < bookIDs.count - 1 }

    var canShuffle: Bool { bookIDs.count > 1 }

    var isEmpty: Bool { bookIDs.isEmpty }

    // MARK: Navigation

    func flip() {
        isFlipped.toggle()
    }

    func showNext() {
        guard canGoForward else { return }
        direction = .forward
        isFlipped = false
        index += 1
    }

    func showPrevious() {
        guard canGoBack else { return }
        direction = .backward
        isFlipped = false
        index -= 1
    }

    /// Deals the deck in a new random order, starting from the top.
    func shuffle() {
        guard canShuffle else { return }
        direction = .forward
        isFlipped = false
        bookIDs.shuffle()
        index = 0
    }

    // MARK: Book actions

    func startReading() {
        guard let book = currentBook else { return }
        shelf.setStatus(.currentlyReading, for: book.id)
    }

    func toggleFinished() {
        guard let book = currentBook else { return }
        shelf.toggleFinished(book.id)
    }

    func moveToWantToRead() {
        guard let book = currentBook else { return }
        shelf.setStatus(.wantToRead, for: book.id)
    }

    func rate(_ stars: Int) {
        guard let book = currentBook else { return }
        shelf.rate(book.id, stars: stars)
    }

    func requestDeletion() {
        booksPendingDeletion = currentBook.map { [$0] } ?? []
    }

    func beginAddingToShelf() {
        bookAddingToShelf = currentBook
    }

    func beginReview() {
        bookBeingReviewed = currentBook
    }

    /// Deletes the book from the account and deals the next card in its place, or the
    /// previous one when it was the last card.
    func delete(_ book: Book) {
        shelf.removeBook(book.id)
        dropFromDeck(book.id)
    }

    /// Takes the book off the Collection shelf the deck was opened from. It stays in the
    /// collection, so only the card goes.
    func removeFromShelf() {
        guard let shelfID, let book = currentBook else { return }
        shelf.removeBooks([book.id], fromShelf: shelfID)
        dropFromDeck(book.id)
    }

    private func dropFromDeck(_ id: Book.ID) {
        guard let removedIndex = bookIDs.firstIndex(of: id) else { return }

        bookIDs.remove(at: removedIndex)
        isFlipped = false
        if removedIndex < index || index >= bookIDs.count {
            direction = .backward
            index = max(index - 1, 0)
        } else {
            direction = .forward
        }
    }

    /// A plain sentence about where this book stands, rather than a status label.
    func statusSentence(for book: Book) -> String {
        switch book.status {
        case .currentlyReading:
            return "You're on page \(book.currentPage) of \(book.pageCount) — \(book.progressPercent)% in, \(ReadingFormat.duration(minutes: book.minutesRemaining)) to go."
        case .finished:
            let when = book.dateFinished.map { " on \(ReadingFormat.longDay($0))" } ?? ""
            let rated = book.rating.map { " You rated it \(ReadingFormat.starPhrase($0))." } ?? ""
            return "Finished\(when).\(rated)"
        case .wantToRead:
            return "On your Want to Read shelf since \(ReadingFormat.monthYear(book.dateAdded)). \(ReadingFormat.capitalizingFirst(ReadingFormat.duration(minutes: book.minutesRemaining))) from start to finish."
        }
    }
}
