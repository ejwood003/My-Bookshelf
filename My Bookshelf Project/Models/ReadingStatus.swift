import Foundation

/// The three shelves a book can live on, in the order the My Books screen shows them.
enum ReadingStatus: String, Codable, CaseIterable, Identifiable {
    case currentlyReading
    case wantToRead
    case finished

    var id: Self { self }

    var label: String {
        switch self {
        case .currentlyReading: "Currently Reading"
        case .wantToRead: "Want to Read"
        case .finished: "Finished"
        }
    }

    var caption: String {
        switch self {
        case .currentlyReading: "Open right now — pick up where you left off."
        case .wantToRead: "Bought, borrowed, and waiting for their turn."
        case .finished: "Read and shelved. Your year so far."
        }
    }

    /// Shown under each option when the reader picks a shelf for a new book.
    var addHint: String {
        switch self {
        case .currentlyReading: "Open it now and start tracking pages."
        case .wantToRead: "Park it until you are ready to choose."
        case .finished: "Already read — counts towards this year."
        }
    }

    var emptyMessage: String {
        switch self {
        case .currentlyReading: "Nothing open at the moment. Choose your next book and it'll appear here."
        case .wantToRead: "Nothing waiting — you've read everything you own."
        case .finished: "Nothing finished yet. Your first one will land here."
        }
    }

    var systemImage: String {
        switch self {
        case .currentlyReading: "book"
        case .wantToRead: "bookmark"
        case .finished: "checkmark.seal"
        }
    }
}
