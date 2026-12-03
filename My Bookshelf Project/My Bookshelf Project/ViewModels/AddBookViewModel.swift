import Foundation
import Observation

/// Adding a book the reader already owns. Title and author are the only things asked for;
/// everything else has a sensible default, or can be filled in from Open Library.
@Observable
final class AddBookViewModel {
    var title = ""
    var author = ""
    var status: ReadingStatus
    var pagesText = "" {
        didSet {
            let digits = String(pagesText.filter { $0.isASCII && $0.isNumber }.prefix(5))
            if digits != pagesText { pagesText = digits }
        }
    }
    var genre = ""
    var blurb = ""
    /// Used only when the book is added as Finished.
    var dateFinished = Date.now
    private(set) var coverImageURL: URL?
    private(set) var moods: [String] = []
    private(set) var errorMessage: String?

    var searchQuery = ""
    private(set) var searchResults: [OpenLibraryBook] = []
    private(set) var isSearching = false
    private(set) var searchMessage: String?
    private(set) var selectedResultID: OpenLibraryBook.ID?

    @ObservationIgnored private let shelf: BookshelfViewModel
    @ObservationIgnored private let library: OpenLibraryService
    /// Told about the book once it has been added, so a caller can do more with it.
    @ObservationIgnored private let onAdded: ((Book) -> Void)?

    init(
        shelf: BookshelfViewModel,
        defaultStatus: ReadingStatus,
        library: OpenLibraryService = OpenLibraryService(),
        onAdded: ((Book) -> Void)? = nil
    ) {
        self.shelf = shelf
        self.library = library
        self.onAdded = onAdded
        status = defaultStatus
    }

    /// What the new book will look like on the shelf, updated as the reader types.
    var previewBook: Book {
        let pages = Int(pagesText) ?? Book.defaultPageCount
        return Book(
            id: "preview",
            title: title.isEmpty ? "Untitled" : title,
            author: author.isEmpty ? "Unknown author" : author,
            genre: genre,
            pageCount: pages,
            status: status,
            currentPage: 0,
            blurb: blurb,
            moods: moods,
            coverPalette: CoverPalette.forTitle(title),
            coverImageURL: coverImageURL,
            dateAdded: .now,
            dateStarted: nil,
            dateFinished: nil,
            rating: nil,
            lastSkippedAt: nil,
            pageBeforeFinishing: nil
        )
    }

    // MARK: Open Library

    func search() async {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            searchResults = []
            searchMessage = nil
            return
        }

        isSearching = true
        defer { isSearching = false }

        do {
            let results = try await library.search(query)
            searchResults = results
            searchMessage = results.isEmpty ? "No matches on Open Library. You can still type the details below." : nil
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            searchResults = []
            searchMessage = "Couldn't reach Open Library. Check your connection, or just type the details below."
        }
    }

    /// Fills the form from a search result, then fetches a short description to go with it.
    func select(_ result: OpenLibraryBook) async {
        selectedResultID = result.id
        title = result.title
        author = result.author
        pagesText = result.pageCount.map(String.init) ?? ""
        genre = result.suggestedGenre
        moods = result.suggestedMoods
        coverImageURL = result.coverURL
        errorMessage = nil

        blurb = ""
        if let summary = await library.summary(for: result), selectedResultID == result.id {
            blurb = String(summary.prefix(500))
        }
    }

    func clearSelection() {
        selectedResultID = nil
        coverImageURL = nil
        moods = []
    }

    // MARK: Saving

    /// Adds the book, or shows why it can't be added. Returns true when the sheet can close.
    func save() -> Bool {
        let draft = NewBookDraft(
            title: title,
            author: author,
            status: status,
            pageCount: Int(pagesText),
            genre: genre,
            blurb: blurb,
            moods: moods,
            coverImageURL: coverImageURL,
            dateFinished: status == .finished ? dateFinished : nil
        )

        do {
            let book = try shelf.addBook(draft)
            onAdded?(book)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
