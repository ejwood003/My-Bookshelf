import Foundation
import Observation

/// One shelf as the My Books screen draws it: either a reading-status shelf from the Queue,
/// or one of the reader's own Collection shelves.
struct ShelfSection: Identifiable {
    enum Kind: Hashable {
        case status(ReadingStatus)
        case collection(CollectionShelf.ID)

        var isCollection: Bool {
            if case .collection = self { true } else { false }
        }
    }

    let kind: Kind
    let title: String
    let books: [Book]

    var id: Kind { kind }

    var status: ReadingStatus? {
        if case .status(let status) = kind { status } else { nil }
    }

    var collectionID: CollectionShelf.ID? {
        if case .collection(let id) = kind { id } else { nil }
    }

    var emptyMessage: String {
        status?.emptyMessage ?? "Nothing on this shelf yet. Tap + to add books."
    }
}

/// The two halves of My Books: what the reader is working through, and the shelves they
/// have made for what they've read.
enum ShelfMode: String, CaseIterable, Identifiable {
    case queue
    case collection

    var id: Self { self }

    var label: String {
        switch self {
        case .queue: "Queue"
        case .collection: "Collection"
        }
    }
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
    /// The reader's own arrangement (and, for a book they haven't placed, the usual order).
    case relevance
    case author
    case title
    /// Finished books and Collection shelves: the highest rated first, unrated last.
    case rating
    /// Finished books and Collection shelves: the most recently finished first.
    case dateFinished
    /// Currently Reading: the furthest along first.
    case progress

    var id: Self { self }

    var label: String {
        switch self {
        case .relevance: "My Order"
        case .author: "Author"
        case .title: "Title"
        case .rating: "Rating"
        case .dateFinished: "Date Finished"
        case .progress: "Progress"
        }
    }

    /// The sorts every shelf has, offered by the button at the top of the screen.
    static let general: [ShelfSortOrder] = [.relevance, .author, .title]

    /// What one shelf can be sorted by.
    static func options(for kind: ShelfSection.Kind) -> [ShelfSortOrder] {
        switch kind {
        case .status(.wantToRead): general
        case .status(.currentlyReading): general + [.progress]
        case .status(.finished), .collection: general + [.rating, .dateFinished]
        }
    }
}

/// A book ticked in Select mode. The shelf is part of it because the same book can be on
/// several Collection shelves, and "remove from shelf" needs to know which one.
struct SelectionItem: Hashable {
    let kind: ShelfSection.Kind
    let bookID: Book.ID
}

/// What the shelf editor sheet is for.
enum ShelfEditorRequest: Identifiable, Hashable {
    case new
    case rename(CollectionShelf.ID)

    var id: String {
        switch self {
        case .new: "new"
        case .rename(let id): "rename-\(id)"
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
    /// How each shelf is sorted. A shelf that isn't here is in "My Order".
    private(set) var sortOrders: [ShelfSection.Kind: ShelfSortOrder] = [:]
    /// Queue or Collection. Changing it clears anything ticked in Select mode.
    var mode: ShelfMode = .queue {
        didSet {
            if oldValue != mode { selection = [] }
        }
    }
    /// Which shelf the add-book sheet was opened from, or nil when it is closed.
    var addingTo: ReadingStatus?
    var deck: DeckRequest?
    /// The books waiting on "Delete from my books" to be confirmed.
    var booksPendingDeletion: [Book] = []
    var toast: ToastMessage?
    /// The new or rename shelf sheet, when open.
    var shelfEditor: ShelfEditorRequest?
    /// The Collection shelf waiting on "Delete shelf" to be confirmed.
    var shelfPendingDeletion: CollectionShelf?
    /// The book whose "Add to shelf" sheet is open.
    var bookAddingToShelf: Book?
    /// The Collection shelf whose "Add books" sheet is open.
    var shelfReceivingBooks: CollectionShelf?
    /// The book whose rating and review sheet is open.
    var bookBeingReviewed: Book?
    /// The shelf (Queue or Collection) whose "Reorder books" sheet is open.
    var arranging: ShelfSection.Kind?
    /// Whether the "Reorder shelves" sheet is open.
    var isArrangingShelves = false

    private(set) var isSelecting = false
    private(set) var selection: Set<SelectionItem> = []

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

    /// The shelves for the current mode. Queue shelves follow the sort order; Collection shelves
    /// keep the order the reader dragged them into.
    var sections: [ShelfSection] {
        _ = shelf.revision
        switch mode {
        case .queue:
            return ReadingStatus.allCases.map { status in
                ShelfSection(kind: .status(status), title: status.label, books: sorted(shelf.books(on: status), using: sortOrder(for: .status(status))))
            }
        case .collection:
            return shelf.collections.map { collection in
                ShelfSection(kind: .collection(collection.id), title: collection.name,
                             books: sorted(shelf.books(on: collection), using: sortOrder(for: .collection(collection.id))))
            }
        }
    }

    var hasNoBooks: Bool {
        _ = shelf.revision
        return shelf.books.isEmpty
    }

    // MARK: Actions

    func sortOrder(for kind: ShelfSection.Kind) -> ShelfSortOrder {
        sortOrders[kind] ?? .relevance
    }

    /// Sorts one shelf. An order the shelf doesn't offer is ignored.
    func setSortOrder(_ order: ShelfSortOrder, for kind: ShelfSection.Kind) {
        guard ShelfSortOrder.options(for: kind).contains(order) else { return }
        sortOrders[kind] = order == .relevance ? nil : order
    }

    /// Sorts every shelf on the current page the same way (the button at the top of the screen).
    func setSortOrderForAll(_ order: ShelfSortOrder) {
        guard ShelfSortOrder.general.contains(order) else { return }
        for section in sections {
            setSortOrder(order, for: section.kind)
        }
    }

    /// The sort every shelf on this page shares, or nil when they differ.
    var commonSortOrder: ShelfSortOrder? {
        let orders = Set(sections.map { sortOrder(for: $0.kind) })
        guard orders.count == 1, let only = orders.first, ShelfSortOrder.general.contains(only) else { return nil }
        return only
    }

    func openDeck(at book: Book, in section: ShelfSection) {
        deck = DeckRequest(title: section.title, bookIDs: section.books.map(\.id), startID: book.id, shelfID: section.collectionID)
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

    /// Drag and drop on a Queue shelf. A book dropped on another book of the same shelf goes just
    /// before it; dropped on the shelf itself it goes last. A book from another shelf is moved
    /// here first, then placed. Returns false for a book that can't be found.
    @discardableResult
    func reorder(_ id: Book.ID, before targetID: Book.ID?, inQueue status: ReadingStatus) -> Bool {
        guard let book = shelf.book(withID: id) else { return false }
        if book.status != status {
            shelf.setStatus(status, for: id)
        }
        shelf.moveBook(id, before: targetID, inStatus: status)
        // The shelf shows the reader's order, so the drop is visible whatever sort was chosen.
        sortOrders[.status(status)] = nil
        return true
    }

    func moveToWantToRead(_ book: Book) {
        shelf.setStatus(.wantToRead, for: book.id)
    }

    // MARK: Collection shelves

    func beginNewShelf() {
        shelfEditor = .new
    }

    func beginEditing(_ shelfID: CollectionShelf.ID) {
        shelfEditor = .rename(shelfID)
    }

    func beginAddingToShelf(_ book: Book) {
        bookAddingToShelf = book
    }

    func beginAddingBooks(to shelfID: CollectionShelf.ID) {
        shelfReceivingBooks = shelf.collection(withID: shelfID)
    }

    /// Says what "Add books" just did, once its sheet has put the books on the shelf.
    func didAddBooks(added: Int, markedFinished: Int, to shelfName: String) {
        guard added > 0 else { return }
        var text = added == 1 ? "1 book was added to \(shelfName)" : "\(added) books were added to \(shelfName)"
        if markedFinished > 0 {
            text += markedFinished == added ? " and marked as finished" : ", \(markedFinished) marked as finished"
        }
        toast = ToastMessage(text: text, systemImage: "books.vertical.fill")
    }

    func beginReview(of book: Book) {
        bookBeingReviewed = book
    }

    func requestShelfDeletion(_ shelfID: CollectionShelf.ID) {
        shelfPendingDeletion = shelf.collection(withID: shelfID)
    }

    /// Deletes the shelf only. Its books stay in the collection.
    func deleteShelf(_ collection: CollectionShelf) {
        shelf.deleteCollection(collection.id)
        selection = selection.filter { $0.kind != .collection(collection.id) }
        toast = ToastMessage(text: "\(collection.name) was deleted. Its books are still in your collection.", systemImage: "trash.fill")
    }

    /// Drag to reorder inside a Collection shelf.
    func reorder(_ bookID: Book.ID, before targetID: Book.ID?, in shelfID: CollectionShelf.ID) {
        shelf.moveBook(bookID, before: targetID, onShelf: shelfID)
        sortOrders[.collection(shelfID)] = nil
    }

    func canMoveShelf(_ shelfID: CollectionShelf.ID, by direction: Int) -> Bool {
        _ = shelf.revision
        return shelf.canMoveCollection(shelfID, by: direction)
    }

    /// Moves a whole shelf one place up (-1) or down (+1) in the Collection.
    func moveShelf(_ shelfID: CollectionShelf.ID, by direction: Int) {
        shelf.moveCollection(shelfID, by: direction)
    }

    /// What the "Reorder books" sheet is showing: the shelf's name and its books in order.
    var arrangedShelf: (title: String, books: [Book])? {
        _ = shelf.revision
        switch arranging {
        case .status(let status)?:
            return (status.label, shelf.books(on: status))
        case .collection(let id)?:
            guard let collection = shelf.collection(withID: id) else { return nil }
            return (collection.name, shelf.books(on: collection))
        case nil:
            return nil
        }
    }

    func beginArranging(_ kind: ShelfSection.Kind) {
        arranging = kind
    }

    /// Drag handles on the "Reorder books" sheet.
    func moveBooks(on kind: ShelfSection.Kind, fromOffsets source: IndexSet, toOffset destination: Int) {
        switch kind {
        case .status(let status):
            shelf.moveBooks(inStatus: status, fromOffsets: source, toOffset: destination)
            // The shelf now shows the reader's order, which is what they just made.
            sortOrders[kind] = nil
        case .collection(let id):
            shelf.moveBooks(onShelf: id, fromOffsets: source, toOffset: destination)
            sortOrders[kind] = nil
        }
    }

    /// Drag handles on the "Reorder shelves" sheet.
    func moveShelves(fromOffsets source: IndexSet, toOffset destination: Int) {
        shelf.moveCollections(fromOffsets: source, toOffset: destination)
    }

    /// Takes one book off one shelf. The book stays in the collection.
    func removeFromShelf(_ book: Book, shelfID: CollectionShelf.ID) {
        shelf.removeBooks([book.id], fromShelf: shelfID)
        let name = shelf.collection(withID: shelfID)?.name ?? "the shelf"
        toast = ToastMessage(text: "\(book.title) was taken off \(name)", systemImage: "minus.circle.fill")
    }

    // MARK: Deleting

    func requestDeletion(of book: Book) {
        booksPendingDeletion = [book]
    }

    /// Deletes the books for good, from any shelf, and says how many went.
    func delete(_ books: [Book]) {
        guard !books.isEmpty else { return }
        shelf.removeBooks(Set(books.map(\.id)))
        selection = selection.filter { item in !books.contains { $0.id == item.bookID } }
        if books.count == 1, let book = books.first {
            toast = ToastMessage(text: "\(book.title) was deleted from your books", systemImage: "trash.fill")
        } else {
            toast = ToastMessage(text: "\(books.count) books were deleted from your books", systemImage: "trash.fill")
        }
        if selection.isEmpty { isSelecting = false }
    }

    // MARK: Select mode

    func startSelecting() {
        selection = []
        isSelecting = true
    }

    func stopSelecting() {
        selection = []
        isSelecting = false
    }

    func toggleSelection(of book: Book, in kind: ShelfSection.Kind) {
        let item = SelectionItem(kind: kind, bookID: book.id)
        if selection.contains(item) {
            selection.remove(item)
        } else {
            selection.insert(item)
        }
    }

    func isSelected(_ book: Book, in kind: ShelfSection.Kind) -> Bool {
        selection.contains(SelectionItem(kind: kind, bookID: book.id))
    }

    func selectAll() {
        selection = Set(sections.flatMap { section in
            section.books.map { SelectionItem(kind: section.kind, bookID: $0.id) }
        })
    }

    /// How many different books are ticked (a book on two shelves counts once).
    var selectedCount: Int {
        Set(selection.map(\.bookID)).count
    }

    /// Whether any ticked book is on a Collection shelf, so "Remove from shelf" makes sense.
    var selectionIncludesShelfBooks: Bool {
        selection.contains { $0.kind.isCollection }
    }

    func requestDeletionOfSelection() {
        let ids = Set(selection.map(\.bookID))
        booksPendingDeletion = shelf.books.filter { ids.contains($0.id) }
    }

    /// Takes every ticked book off the Collection shelf it was ticked on.
    func removeSelectionFromShelves() {
        var byShelf: [CollectionShelf.ID: Set<Book.ID>] = [:]
        for item in selection {
            if case .collection(let shelfID) = item.kind {
                byShelf[shelfID, default: []].insert(item.bookID)
            }
        }
        guard !byShelf.isEmpty else { return }

        var count = 0
        for (shelfID, ids) in byShelf {
            shelf.removeBooks(ids, fromShelf: shelfID)
            count += ids.count
        }
        toast = ToastMessage(
            text: "\(ReadingFormat.pluralize(count, "book")) taken off the shelf",
            systemImage: "minus.circle.fill"
        )
        stopSelecting()
    }

    // MARK: Sorting

    /// `books` (already in the reader's own order) arranged by a shelf's chosen sort.
    private func sorted(_ books: [Book], using order: ShelfSortOrder) -> [Book] {
        func byTitle(_ lhs: Book, _ rhs: Book) -> Bool {
            lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
        func newerFinish(_ lhs: Book, _ rhs: Book) -> Bool? {
            lhs.dateFinished == rhs.dateFinished ? nil : (lhs.dateFinished ?? .distantPast) > (rhs.dateFinished ?? .distantPast)
        }

        switch order {
        case .relevance:
            return books
        case .title:
            return books.sorted(by: byTitle)
        case .author:
            return books.sorted { ($0.author, $0.title) < ($1.author, $1.title) }
        case .dateFinished:
            return books.sorted { newerFinish($0, $1) ?? byTitle($0, $1) }
        case .rating:
            return books.sorted {
                if $0.rating != $1.rating { return ($0.rating ?? 0) > ($1.rating ?? 0) }
                return newerFinish($0, $1) ?? byTitle($0, $1)
            }
        case .progress:
            return books.sorted {
                if $0.progress != $1.progress { return $0.progress > $1.progress }
                return byTitle($0, $1)
            }
        }
    }
}
