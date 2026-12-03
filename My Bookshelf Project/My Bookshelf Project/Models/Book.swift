import Foundation

/// A single book in the reader's personal collection.
struct Book: Identifiable, Codable, Hashable {
    /// Average minutes an unhurried reader spends on one page.
    static let minutesPerPage = 1.2
    static let defaultPageCount = 300
    static let maxReviewLength = 1000

    let id: String
    var title: String
    var author: String
    var genre: String
    var pageCount: Int
    var status: ReadingStatus
    /// How far into the book the reader is. Always 0 for unstarted books.
    var currentPage: Int
    /// One or two sentences to help the reader remember why they bought it.
    var blurb: String
    /// Short descriptors ("cozy", "twisty") used to match a book to the reader's mood.
    var moods: [String]
    var coverPalette: CoverPalette
    /// A real cover from Open Library, when the book was found there.
    var coverImageURL: URL?
    var dateAdded: Date
    var dateStarted: Date?
    var dateFinished: Date?
    /// 1–5 stars, only set once a book is finished.
    var rating: Int?
    /// What the reader wrote about the book. Can only be written while the book is finished,
    /// and is kept (not hidden) if the book is reopened.
    var review: String?
    /// Set by "Save for later" so the same book is not suggested again straight away.
    var lastSkippedAt: Date?
    /// Where the bookmark was before the book was marked finished, so un-finishing can put it back.
    var pageBeforeFinishing: Int?
    /// Where the reader dragged this book on its shelf (0 is first). Nil until they arrange the
    /// shelf, and cleared when the book moves to another shelf. Books without one follow the
    /// ones that have one, most relevant first.
    var position: Int?

    /// The real cover bundled with the app for the starting collection. Derived from the id
    /// rather than stored, so shelves saved before covers were added still pick them up.
    var bundledCoverName: String? {
        SeedData.bundledCoverIDs.contains(id) ? "cover-\(id)" : nil
    }

    // MARK: Computed reading figures

    var progress: Double {
        guard pageCount > 0 else { return 0 }
        return min(max(Double(currentPage) / Double(pageCount), 0), 1)
    }

    var progressPercent: Int {
        Int((progress * 100).rounded(.toNearestOrEven))
    }

    var pagesRemaining: Int {
        max(pageCount - currentPage, 0)
    }

    /// Estimated time left, used to answer "do I have time for this book?".
    var minutesRemaining: Int {
        Int((Double(pagesRemaining) * Self.minutesPerPage).rounded(.toNearestOrEven))
    }

    // MARK: Status rules

    /// Keeps a book's dates, page count and status consistent with each other. Every
    /// shelf change goes through here so the three screens can never disagree.
    /// `finishedOn` is the day a book was finished when it isn't today (never later than today).
    mutating func move(to newStatus: ReadingStatus, rating newRating: Int? = nil, finishedOn: Date? = nil, today: Date) {
        switch newStatus {
        case .wantToRead:
            currentPage = 0
            dateStarted = nil
            dateFinished = nil

        case .currentlyReading:
            // Re-reading a finished book starts the progress bar over.
            if status == .finished || currentPage >= pageCount {
                currentPage = 0
            }
            dateStarted = dateStarted ?? today
            dateFinished = nil
            lastSkippedAt = nil

        case .finished:
            if status != .finished {
                pageBeforeFinishing = currentPage
            }
            currentPage = pageCount
            let finishedDay = min(finishedOn ?? today, today)
            dateStarted = min(dateStarted ?? finishedDay, finishedDay)
            dateFinished = finishedDay
            lastSkippedAt = nil
            if let newRating {
                rating = newRating
            }
        }

        if newStatus != .finished {
            pageBeforeFinishing = nil
        }
        // A new shelf means a new place: the old position belongs to the old shelf.
        if newStatus != status {
            position = nil
        }
        status = newStatus
    }

    /// Changes the day a finished book was finished. It can't be in the future, and the book can't
    /// have been started after it was finished.
    mutating func setDateFinished(_ date: Date, today: Date) {
        guard status == .finished else { return }
        let day = min(date, today)
        dateFinished = day
        if let started = dateStarted, started > day {
            dateStarted = day
        }
    }

    /// Records a page. The page number itself decides which shelf the book belongs on,
    /// so the reader never has to update a status and a page count separately.
    mutating func recordPage(_ page: Int, today: Date) {
        let previousPage = currentPage
        currentPage = min(max(page, 0), pageCount)

        if currentPage >= pageCount && pageCount > 0 {
            move(to: .finished, rating: rating, today: today)
            pageBeforeFinishing = previousPage
        } else if currentPage > 0 {
            move(to: .currentlyReading, rating: rating, today: today)
        } else if status == .finished {
            move(to: .currentlyReading, rating: rating, today: today)
        }
    }

    /// Takes a book off the Finished shelf. If the reader had a bookmark in it before
    /// finishing, it goes back to Currently Reading at that page; otherwise it waits again.
    mutating func reopen(today: Date) {
        guard status == .finished else { return }

        if let page = pageBeforeFinishing, page > 0, page < pageCount {
            status = .currentlyReading
            currentPage = page
            dateStarted = dateStarted ?? today
            dateFinished = nil
            pageBeforeFinishing = nil
            position = nil
        } else {
            move(to: .wantToRead, today: today)
        }
    }

    // MARK: Ordering

    /// The order a shelf shows its books in: the reader's own arrangement first, then anything
    /// they haven't placed yet, most relevant first.
    static func isOrderedBefore(_ lhs: Book, _ rhs: Book) -> Bool {
        switch (lhs.position, rhs.position) {
        case let (left?, right?) where left != right: return left < right
        case (.some, nil): return true
        case (nil, .some): return false
        default: return isMoreRelevant(lhs, rhs)
        }
    }

    /// Within a shelf, show the most relevant books first: the latest finished, then the
    /// furthest along, then the newest arrivals, then alphabetical.
    static func isMoreRelevant(_ lhs: Book, _ rhs: Book) -> Bool {
        let lhsFinished = lhs.status == .finished ? lhs.dateFinished : nil
        let rhsFinished = rhs.status == .finished ? rhs.dateFinished : nil
        if lhsFinished != rhsFinished {
            switch (lhsFinished, rhsFinished) {
            case let (lhsDate?, rhsDate?): return lhsDate > rhsDate
            case (.some, nil): return true
            default: return false
            }
        }

        let lhsProgress = lhs.status == .currentlyReading ? lhs.progressPercent : 0
        let rhsProgress = rhs.status == .currentlyReading ? rhs.progressPercent : 0
        if lhsProgress != rhsProgress {
            return lhsProgress > rhsProgress
        }

        if lhs.dateAdded != rhs.dateAdded {
            return lhs.dateAdded > rhs.dateAdded
        }

        return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
    }

    static func makeID() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).lowercased()
    }
}

/// The colour theme a drawn cover uses. The colours themselves live with the views.
enum CoverPalette: String, Codable, CaseIterable {
    case clay, sage, indigo, plum, amber, teal, rust, slate, moss, cocoa, sand, ink

    /// Derives a stable cover colour from the title so a new book looks at home on the shelf.
    static func forTitle(_ title: String) -> CoverPalette {
        var hash: Int32 = 7
        for unit in title.utf16 {
            hash = hash &* 31 &+ Int32(unit)
        }
        return allCases[Int(hash.magnitude % UInt32(allCases.count))]
    }
}
