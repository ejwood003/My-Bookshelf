import Foundation

/// What the reader typed (or found on Open Library) before it becomes a book on the shelf.
struct NewBookDraft {
    var title = ""
    var author = ""
    var status: ReadingStatus = .wantToRead
    /// Blank means "I don't know", which is common for a book shelved from memory.
    var pageCount: Int?
    var genre = ""
    var blurb = ""
    var moods: [String] = []
    var coverImageURL: URL?
    /// The day it was finished, for a book added as Finished. Nil means today.
    var dateFinished: Date?

    /// Checks the draft and returns a cleaned-up copy, or throws the message the reader sees.
    func validated() throws(BookValidationError) -> NewBookDraft {
        var clean = self
        clean.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        clean.author = author.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !clean.title.isEmpty else { throw .missingTitle }
        guard clean.title.count <= 200 else { throw .titleTooLong }
        guard !clean.author.isEmpty else { throw .missingAuthor }
        guard clean.author.count <= 120 else { throw .authorTooLong }

        let pages = pageCount ?? Book.defaultPageCount
        guard (1...10_000).contains(pages) else { throw .invalidPageCount }
        clean.pageCount = pages

        let genre = genre.trimmingCharacters(in: .whitespacesAndNewlines)
        clean.genre = genre.isEmpty ? "Unsorted" : String(genre.prefix(60))
        clean.blurb = String(blurb.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
        return clean
    }
}

enum BookValidationError: LocalizedError {
    case missingTitle
    case titleTooLong
    case missingAuthor
    case authorTooLong
    case invalidPageCount

    var errorDescription: String? {
        switch self {
        case .missingTitle: "A book needs a title."
        case .titleTooLong: "That title is too long."
        case .missingAuthor: "A book needs an author."
        case .authorTooLong: "That author name is too long."
        case .invalidPageCount: "Page count must be a whole number between 1 and 10,000."
        }
    }
}
