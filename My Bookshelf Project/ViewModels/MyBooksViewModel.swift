import Foundation
import Observation

/// One shelf as the My Books screen draws it.
struct ShelfSection: Identifiable {
    let status: ReadingStatus
    let books: [Book]

    var id: ReadingStatus { status }
}

enum ShelfLayout: String, CaseIterable, Identifiable {
    /// Covers standing on wooden planks.
    case shelves
    /// A checklist, one row per book.
    case checklist

    var id: Self { self }

    var label: String {
        switch self {
        case .shelves: "Shelves"
        case .checklist: "Checklist"
        }
    }

    var systemImage: String {
        switch self {
        case .shelves: "books.vertical"
        case .checklist: "checklist"
        }
    }
}

enum ShelfSortOrder: String, CaseIterable, Identifiable {
    case relevance
    case title
    case author
    case shuffled

    var id: Self { self }

    var label: String {
        switch self {
        case .relevance: "Most relevant"
        case .title: "Title"
        case .author: "Author"
        case .shuffled: "Shuffled"
        }
    }
}

/// Screen 1 — what do I have?
@Observable
final class MyBooksViewModel {
    private static let layoutKey = "myBooksLayout"

    var layout: ShelfLayout {
        didSet { UserDefaults.standard.set(layout.rawValue, forKey: Self.layoutKey) }
    }
    var sortOrder: ShelfSortOrder = .relevance
    /// Which shelf the add-book sheet was opened from, or nil when it is closed.
    var addingTo: ReadingStatus?
    var deck: DeckRequest?
    var isConfirmingReset = false

    /// The random order used while `sortOrder` is `.shuffled`.
    private var shuffledIDs: [Book.ID] = []
    @ObservationIgnored private let shelf: BookshelfViewModel

    init(shelf: BookshelfViewModel) {
        self.shelf = shelf
        layout = UserDefaults.standard.string(forKey: Self.layoutKey).flatMap(ShelfLayout.init) ?? .shelves
    }

    var summary: CollectionSummary { shelf.summary }

    var goal: GoalProgress { shelf.goal }

    /// The open book furthest along, offered as the one to pick back up.
    var upNext: Book? {
        _ = shelf.revision
        return shelf.books(on: .currentlyReading).first
    }

    var collectionProgressText: String {
        "\(summary.finished) of \(ReadingFormat.pluralize(summary.totalBooks, "book")) read · \(Int((summary.finishedFraction * 100).rounded()))%"
    }

    var sections: [ShelfSection] {
        _ = shelf.revision
        return ReadingStatus.allCases.map { status in
            ShelfSection(status: status, books: sorted(shelf.books(on: status)))
        }
    }

    // MARK: Actions

    /// Randomly rearranges every shelf. Pressing it again deals a new order.
    func shuffle() {
        shuffledIDs = shelf.books.map(\.id).shuffled()
        sortOrder = .shuffled
    }

    func setSortOrder(_ order: ShelfSortOrder) {
        if order == .shuffled {
            shuffle()
        } else {
            sortOrder = order
        }
    }

    func openDeck(at book: Book, in section: ShelfSection) {
        deck = DeckRequest(title: section.status.label, bookIDs: section.books.map(\.id), startID: book.id)
    }

    func toggleFinished(_ book: Book) {
        shelf.toggleFinished(book.id)
    }

    /// Drag and drop between shelves. Returns false for a drop the shelf can't use: an unknown
    /// book, or one dropped back where it already is.
    @discardableResult
    func move(_ id: Book.ID, to status: ReadingStatus) -> Bool {
        guard let book = shelf.book(withID: id), book.status != status else { return false }
        shelf.setStatus(status, for: id)
        return true
    }

    func moveToWantToRead(_ book: Book) {
        shelf.setStatus(.wantToRead, for: book.id)
    }

    func remove(_ book: Book) {
        shelf.removeBook(book.id)
    }

    func resetShelf() {
        shelf.resetToSampleShelf()
        sortOrder = .relevance
    }

    // MARK: Sorting

    private func sorted(_ books: [Book]) -> [Book] {
        switch sortOrder {
        case .relevance:
            return books
        case .title:
            return books.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .author:
            return books.sorted { ($0.author, $0.title) < ($1.author, $1.title) }
        case .shuffled:
            // Books added after the shuffle go to the end rather than jumping around.
            let positions = Dictionary(uniqueKeysWithValues: shuffledIDs.enumerated().map { ($1, $0) })
            return books.sorted { (positions[$0.id] ?? .max) < (positions[$1.id] ?? .max) }
        }
    }
}
