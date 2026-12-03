import Foundation

/// The reader's whole collection, persisted as a single document.
struct Bookshelf: Codable {
    var readerName: String
    var goal: ReadingGoal
    var books: [Book]
    /// The reader's own shelves for finished books, in the order they appear.
    var collections: [CollectionShelf]

    init(readerName: String, goal: ReadingGoal, books: [Book], collections: [CollectionShelf] = []) {
        self.readerName = readerName
        self.goal = goal
        self.books = books
        self.collections = collections
    }

    /// Shelves saved before Collection existed have no `collections`, which just means none.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        readerName = try container.decode(String.self, forKey: .readerName)
        goal = try container.decode(ReadingGoal.self, forKey: .goal)
        books = try container.decode([Book].self, forKey: .books)
        collections = try container.decodeIfPresent([CollectionShelf].self, forKey: .collections) ?? []
    }

    /// A new account's shelf before the first-run choice: no books, no shelves.
    static func empty(calendar: Calendar = .current, now: Date = .now) -> Bookshelf {
        Bookshelf(
            readerName: "",
            goal: ReadingGoal(year: calendar.component(.year, from: now), targetBooks: 20),
            books: []
        )
    }
}

struct ReadingGoal: Codable, Hashable {
    static let allowedTargets = 1...500

    var year: Int
    var targetBooks: Int
}

/// The four numbers at the top of My Books.
struct CollectionSummary {
    var totalBooks: Int
    var currentlyReading: Int
    var wantToRead: Int
    var finished: Int
    var pagesInProgress: Int

    /// The share of the collection that has made it to the Finished shelf.
    var finishedFraction: Double {
        totalBooks == 0 ? 0 : Double(finished) / Double(totalBooks)
    }
}

/// How the yearly goal is going, including whether the reader is keeping pace.
struct GoalProgress {
    var year: Int
    var targetBooks: Int
    var booksFinished: Int
    /// How many books a steady reader would have finished by today.
    var expectedByNow: Double

    var fraction: Double {
        targetBooks <= 0 ? 0 : min(Double(booksFinished) / Double(targetBooks), 1)
    }

    var percentComplete: Int {
        Int((fraction * 100).rounded(.toNearestOrEven))
    }

    var booksRemaining: Int {
        max(targetBooks - booksFinished, 0)
    }

    var isMet: Bool {
        booksRemaining == 0
    }

    var paceDescription: String {
        if isMet {
            return "Goal met. Anything else this year is a bonus."
        }
        let difference = booksFinished - Int(expectedByNow.rounded(.down))
        switch difference {
        case 1...: return "\(ReadingFormat.pluralize(difference, "book")) ahead of pace."
        case 0: return "Right on pace for the year."
        default: return "\(ReadingFormat.pluralize(-difference, "book")) behind pace — a short read would help."
        }
    }
}

extension Bookshelf {
    var summary: CollectionSummary {
        let reading = books.filter { $0.status == .currentlyReading }
        return CollectionSummary(
            totalBooks: books.count,
            currentlyReading: reading.count,
            wantToRead: books.filter { $0.status == .wantToRead }.count,
            finished: books.filter { $0.status == .finished }.count,
            pagesInProgress: reading.reduce(0) { $0 + $1.pagesRemaining }
        )
    }

    func goalProgress(calendar: Calendar, now: Date = .now) -> GoalProgress {
        let finishedThisYear = books.filter { book in
            guard book.status == .finished, let finished = book.dateFinished else { return false }
            return calendar.component(.year, from: finished) == goal.year
        }.count

        var elapsedFraction = 1.0
        if calendar.component(.year, from: now) == goal.year,
           let year = calendar.dateInterval(of: .year, for: now) {
            elapsedFraction = now.timeIntervalSince(year.start) / year.duration
        }

        return GoalProgress(
            year: goal.year,
            targetBooks: goal.targetBooks,
            booksFinished: finishedThisYear,
            expectedByNow: Double(goal.targetBooks) * elapsedFraction
        )
    }
}
