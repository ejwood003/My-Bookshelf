import Foundation
import Testing
#if canImport(My_Bookshelf_Project)
@testable import My_Bookshelf_Project
#else
@testable import App
#endif

/// The rules that keep a book's shelf, page, dates and place consistent with each other.
@MainActor
struct BookRulesTests {
    private let today = Calendar.current.startOfDay(for: .now)

    @Test func finishingMovesTheBookToItsLastPageWithItsRating() {
        var book = makeBook(status: .currentlyReading, pages: 200, page: 40)
        book.move(to: .finished, rating: 4, today: today)

        #expect(book.status == .finished)
        #expect(book.currentPage == 200)
        #expect(book.rating == 4)
        #expect(book.dateFinished == today)
        #expect(book.dateStarted != nil)
        #expect(book.pageBeforeFinishing == 40)
    }

    @Test func reopeningPutsTheBookmarkBack() {
        var book = makeBook(status: .currentlyReading, pages: 200, page: 40)
        book.move(to: .finished, today: today)
        book.reopen(today: today)

        #expect(book.status == .currentlyReading)
        #expect(book.currentPage == 40)
        #expect(book.dateFinished == nil)
    }

    @Test func reopeningABookNeverStartedGoesBackToWantToRead() {
        var book = makeBook(status: .wantToRead)
        book.move(to: .finished, today: today)
        book.reopen(today: today)

        #expect(book.status == .wantToRead)
        #expect(book.currentPage == 0)
    }

    @Test func rereadingKeepsTheRatingAndRestartsTheBar() {
        var book = makeBook(status: .finished, pages: 100, page: 100, rating: 5)
        book.move(to: .currentlyReading, today: today)

        #expect(book.rating == 5)
        #expect(book.currentPage == 0)
    }

    @Test func thePageDecidesTheShelf() {
        var book = makeBook(status: .wantToRead, pages: 100)

        book.recordPage(30, today: today)
        #expect(book.status == .currentlyReading)

        book.recordPage(100, today: today)
        #expect(book.status == .finished)
        #expect(book.currentPage == 100)

        book.recordPage(0, today: today)
        #expect(book.status == .currentlyReading)
        #expect(book.currentPage == 0)
    }

    @Test func aPageOutsideTheBookIsClamped() {
        var book = makeBook(status: .currentlyReading, pages: 100, page: 10)

        book.recordPage(500, today: today)
        #expect(book.currentPage == 100)
        #expect(book.status == .finished)

        var other = makeBook(status: .wantToRead, pages: 100)
        other.recordPage(-5, today: today)
        #expect(other.currentPage == 0)
        #expect(other.status == .wantToRead)
    }

    @Test func progressFigures() {
        let book = makeBook(status: .currentlyReading, pages: 200, page: 50)
        #expect(book.progressPercent == 25)
        #expect(book.pagesRemaining == 150)
        #expect(book.minutesRemaining == 180)
    }

    // MARK: Place on a shelf

    @Test func movingToAnotherShelfLosesThePlace() {
        var book = makeBook(status: .wantToRead, position: 3)
        book.move(to: .currentlyReading, today: today)
        #expect(book.position == nil)
    }

    @Test func recordingAPageOnTheSameShelfKeepsThePlace() {
        var book = makeBook(status: .currentlyReading, pages: 200, page: 10, position: 2)
        book.recordPage(60, today: today)
        #expect(book.position == 2)
    }

    @Test func finishingByReachingTheLastPageLosesThePlace() {
        var book = makeBook(status: .currentlyReading, pages: 100, page: 10, position: 2)
        book.recordPage(100, today: today)
        #expect(book.position == nil)
    }

    @Test func reopeningLosesThePlaceOnTheFinishedShelf() {
        var book = makeBook(status: .currentlyReading, pages: 100, page: 40, position: 1)
        book.move(to: .finished, today: today)
        book.position = 1
        book.reopen(today: today)
        #expect(book.position == nil)
    }

    @Test func booksTheReaderPlacedComeFirstInTheirOrder() {
        let ordered = [makeBook("c", position: 2), makeBook("a", position: 0), makeBook("b", position: 1)]
            .sorted { Book.isOrderedBefore($0, $1) }
        #expect(ordered.map(\.id) == ["a", "b", "c"])
    }

    @Test func unplacedBooksFollowThePlacedOnes() {
        var newer = makeBook("newer")
        newer.dateAdded = Date(timeIntervalSince1970: 1_800_000_000)
        let older = makeBook("older")
        let placed = makeBook("placed", position: 7)

        let ordered = [older, newer, placed].sorted { Book.isOrderedBefore($0, $1) }
        #expect(ordered.map(\.id) == ["placed", "newer", "older"])
    }

    @Test func recentlyFinishedBooksAreMostRelevant() {
        var recent = makeBook("recent", status: .finished, pages: 100, page: 100)
        recent.dateFinished = today
        var earlier = makeBook("earlier", status: .finished, pages: 100, page: 100)
        earlier.dateFinished = Calendar.current.date(byAdding: .day, value: -30, to: today)

        #expect(Book.isMoreRelevant(recent, earlier))
        #expect(!Book.isMoreRelevant(earlier, recent))
    }

    @Test func newBookIDsAreShortAndDistinct() {
        let ids = Set((0..<200).map { _ in Book.makeID() })
        #expect(ids.count == 200)
        #expect(ids.allSatisfy { $0.count == 8 })
    }

    // MARK: Yearly goal

    @Test func goalCountsOnlyBooksFinishedInTheGoalYear() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midYear = calendar.date(from: DateComponents(year: 2026, month: 7, day: 2))!

        func finished(_ id: String, on date: Date) -> Book {
            var book = makeBook(id, status: .finished, pages: 100, page: 100)
            book.dateFinished = date
            return book
        }
        let shelf = Bookshelf(
            readerName: "",
            goal: ReadingGoal(year: 2026, targetBooks: 10),
            books: [
                finished("a", on: calendar.date(from: DateComponents(year: 2026, month: 2, day: 1))!),
                finished("b", on: calendar.date(from: DateComponents(year: 2026, month: 5, day: 1))!),
                finished("lastYear", on: calendar.date(from: DateComponents(year: 2025, month: 12, day: 30))!),
                makeBook("unfinished", status: .currentlyReading, pages: 100, page: 20),
            ]
        )

        let progress = shelf.goalProgress(calendar: calendar, now: midYear)
        #expect(progress.booksFinished == 2)
        #expect(progress.booksRemaining == 8)
        #expect(progress.percentComplete == 20)
        #expect(!progress.isMet)
        // Half the year has gone, so a steady reader would have finished about 5.
        #expect(abs(progress.expectedByNow - 5) < 0.1)
        #expect(progress.paceDescription.contains("behind"))
    }

    @Test func aMetGoalSaysSo() {
        let progress = GoalProgress(year: 2026, targetBooks: 3, booksFinished: 4, expectedByNow: 1)
        #expect(progress.isMet)
        #expect(progress.fraction == 1)
        #expect(progress.paceDescription.contains("Goal met"))
    }
}
