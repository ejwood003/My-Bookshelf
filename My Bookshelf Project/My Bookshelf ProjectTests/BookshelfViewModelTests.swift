import Foundation
import Testing
#if canImport(My_Bookshelf_Project)
@testable import My_Bookshelf_Project
#else
@testable import App
#endif

/// The one collection every screen reads from: changes show at once, go to the server in order,
/// and are undone if the server says no.
@MainActor
struct BookshelfViewModelTests {
    private func draft(_ title: String = "New Book", status: ReadingStatus = .wantToRead) -> NewBookDraft {
        var draft = NewBookDraft()
        draft.title = title
        draft.author = "Someone"
        draft.pageCount = 120
        draft.status = status
        return draft
    }

    /// Three finished books, one reading, three waiting.
    private func sampleBooks() -> [Book] {
        [
            makeBook("f1", status: .finished, pages: 100, page: 100, rating: 5),
            makeBook("f2", status: .finished, pages: 100, page: 100),
            makeBook("f3", status: .finished, pages: 100, page: 100),
            makeBook("r1", status: .currentlyReading, pages: 200, page: 50),
            makeBook("w1"), makeBook("w2"), makeBook("w3"),
        ]
    }

    // MARK: Add, change, delete

    @Test func aNewBookShowsAtOnceAndIsSentToTheServer() async throws {
        let (shelf, remote) = await makeShelf()
        let book = try shelf.addBook(draft("Dune"))

        #expect(shelf.book(withID: book.id)?.title == "Dune")
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["insert:\(book.id)", "bookOrder:\(book.id)"])
        #expect(shelf.saveError == nil)
    }

    @Test func aNewBookCanStartOnAnyShelf() throws {
        let shelf = BookshelfViewModel()
        let reading = try shelf.addBook(draft("A", status: .currentlyReading))
        let done = try shelf.addBook(draft("B", status: .finished))

        #expect(reading.status == .currentlyReading)
        #expect(done.status == .finished)
        #expect(done.currentPage == done.pageCount)
    }

    @Test func aBadDraftIsRefusedAndNothingIsSent() async {
        let (shelf, remote) = await makeShelf()
        var bad = draft()
        bad.title = ""
        #expect(throws: BookValidationError.self) { try shelf.addBook(bad) }
        await shelf.waitForPendingWrites()
        #expect(remote.calls.isEmpty)
        #expect(shelf.books.isEmpty)
    }

    @Test func changesAreSentOneAtATimeInOrder() async throws {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        shelf.recordPage(80, for: "r1")
        shelf.setStatus(.finished, for: "w1", rating: 4)
        shelf.skipForNow("w2")
        await shelf.waitForPendingWrites()

        #expect(remote.calls == ["update:r1", "update:w1", "update:w2"])
    }

    @Test func aRefusedChangeIsUndoneAndSaysSo() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        remote.failing = ["update"]

        shelf.recordPage(80, for: "r1")
        #expect(shelf.book(withID: "r1")?.currentPage == 80) // shown at once
        await shelf.waitForPendingWrites()

        #expect(shelf.book(withID: "r1")?.currentPage == 50) // put back
        #expect(shelf.saveError?.contains("undone") == true)
    }

    @Test func changesQueuedBehindARefusedOneAreDroppedWithIt() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        remote.failing = ["update"]

        shelf.recordPage(80, for: "r1")
        shelf.setStatus(.currentlyReading, for: "w1")
        await shelf.waitForPendingWrites()

        #expect(remote.count("update") == 1)
        #expect(shelf.book(withID: "w1")?.status == .wantToRead)
    }

    @Test func aChangeAfterAFailureStillWorks() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        remote.failing = ["update"]
        shelf.recordPage(80, for: "r1")
        await shelf.waitForPendingWrites()

        remote.failing = []
        shelf.recordPage(90, for: "r1")
        await shelf.waitForPendingWrites()
        #expect(shelf.book(withID: "r1")?.currentPage == 90)
    }

    @Test func finishingABookRingsTheCelebration() async {
        let (shelf, _) = await makeShelf(books: sampleBooks())
        let before = shelf.celebrationCount
        shelf.setStatus(.finished, for: "r1")
        #expect(shelf.celebrationCount == before + 1)

        // Already finished: no second celebration.
        shelf.setStatus(.finished, for: "r1")
        #expect(shelf.celebrationCount == before + 1)
    }

    @Test func theChecklistTickFinishesAndUnfinishes() async {
        let (shelf, _) = await makeShelf(books: sampleBooks())
        shelf.toggleFinished("w1")
        #expect(shelf.book(withID: "w1")?.status == .finished)
        shelf.toggleFinished("w1")
        #expect(shelf.book(withID: "w1")?.status == .wantToRead)
    }

    @Test func deletingBooksAlsoTakesThemOffShelvesAndAsksTheServerOnce() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2", "f3"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)

        shelf.removeBooks(["f1", "f3"])
        #expect(shelf.book(withID: "f1") == nil)
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f2"])

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["delete:f1,f3"])
    }

    @Test func aRefusedDeleteBringsTheBooksBack() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        remote.failing = ["delete"]
        shelf.removeBook("w1")
        await shelf.waitForPendingWrites()
        #expect(shelf.book(withID: "w1") != nil)
    }

    // MARK: Ratings and reviews

    @Test func onlyFinishedBooksCanBeRated() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        shelf.rate("w1", stars: 4)
        #expect(shelf.book(withID: "w1")?.rating == nil)

        shelf.rate("f2", stars: 4)
        #expect(shelf.book(withID: "f2")?.rating == 4)
        shelf.rate("f2", stars: 99)
        #expect(shelf.book(withID: "f2")?.rating == 5)
        shelf.rate("f2", stars: -3)
        #expect(shelf.book(withID: "f2")?.rating == 1)

        await shelf.waitForPendingWrites()
        #expect(remote.calls.allSatisfy { $0 == "update:f2" })
    }

    @Test func reviewsFollowTheRules() throws {
        let shelf = BookshelfViewModel()
        let done = try shelf.addBook(draft("Done", status: .finished))
        let waiting = try shelf.addBook(draft("Waiting"))

        try shelf.setReview("  Lovely.  ", for: done.id)
        #expect(shelf.book(withID: done.id)?.review == "Lovely.")

        #expect(throws: ReviewError.self) { try shelf.setReview("Nope", for: waiting.id) }
        #expect(throws: ReviewError.self) {
            try shelf.setReview(String(repeating: "x", count: Book.maxReviewLength + 1), for: done.id)
        }
        try shelf.setReview(String(repeating: "x", count: Book.maxReviewLength), for: done.id)

        // An empty review deletes it.
        try shelf.setReview("   ", for: done.id)
        #expect(shelf.book(withID: done.id)?.review == nil)
    }

    @Test func aReviewAndRatingSurviveReopeningTheBook() throws {
        let shelf = BookshelfViewModel()
        let book = try shelf.addBook(draft("Done", status: .finished))
        shelf.rate(book.id, stars: 4)
        try shelf.setReview("Keep this", for: book.id)

        shelf.reopen(book.id)
        let reopened = shelf.book(withID: book.id)
        #expect(reopened?.status != .finished)
        #expect(reopened?.rating == 4)
        #expect(reopened?.review == "Keep this")
    }

    // MARK: Yearly goal

    @Test func theGoalIsKeptWithinItsLimits() async {
        let (shelf, remote) = await makeShelf()
        shelf.setGoal(30)
        #expect(shelf.goal.targetBooks == 30)
        shelf.setGoal(0)
        #expect(shelf.goal.targetBooks == 1)
        shelf.setGoal(9_999)
        #expect(shelf.goal.targetBooks == 500)

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["goal:30", "goal:1", "goal:500"])
    }

    @Test func aNewYearStartsANewGoalKeepingTheTarget() async {
        let remote = FakeRemote()
        var stored = Bookshelf.empty()
        stored.goal = ReadingGoal(year: 2000, targetBooks: 42)
        remote.stored = stored

        let shelf = BookshelfViewModel(remote: remote, cache: nil)
        await shelf.load(for: "u")
        await shelf.waitForPendingWrites()

        #expect(shelf.goal.year == Calendar.current.component(.year, from: .now))
        #expect(shelf.goal.targetBooks == 42)
        #expect(remote.calls.contains("goal:42"))
    }

    // MARK: Collection shelves

    @Test func shelvesNeedNamesThatAreNotEmptyLongOrTaken() async throws {
        let (shelf, _) = await makeShelf()
        _ = try shelf.createCollection(named: "Favorites")

        #expect(throws: CollectionError.self) { try shelf.createCollection(named: "   ") }
        #expect(throws: CollectionError.self) { try shelf.createCollection(named: "favorites") }
        #expect(throws: CollectionError.self) {
            try shelf.createCollection(named: String(repeating: "a", count: CollectionShelf.maxNameLength + 1))
        }
        #expect(shelf.collections.count == 1)
    }

    @Test func theTwentyFirstShelfIsRefused() async throws {
        let (shelf, _) = await makeShelf()
        for number in 1...CollectionShelf.maxShelves {
            _ = try shelf.createCollection(named: "Shelf \(number)")
        }
        #expect(throws: CollectionError.self) { try shelf.createCollection(named: "One too many") }
    }

    @Test func renamingKeepsTheSameShelfAndMayChangeOnlyCapitals() async throws {
        let (shelf, remote) = await makeShelf()
        let created = try shelf.createCollection(named: "favorites")
        try shelf.renameCollection(created.id, to: "Favorites")
        _ = try shelf.createCollection(named: "Other")

        #expect(shelf.collection(withID: created.id)?.name == "Favorites")
        #expect(throws: CollectionError.self) { try shelf.renameCollection(created.id, to: "OTHER") }

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["insertShelf:favorites:0", "rename:Favorites", "insertShelf:Other:1"])
    }

    @Test func deletingAShelfLeavesItsBooks() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)
        shelf.deleteCollection("s1")

        #expect(shelf.collections.isEmpty)
        #expect(shelf.book(withID: "f1") != nil)
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["deleteShelf:s1"])
    }

    @Test func onlyFinishedBooksGoOnAShelfAndOnlyOnce() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: [])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)

        shelf.setBook("w1", onShelf: "s1", to: true)   // not finished
        shelf.setBook("f1", onShelf: "s1", to: true)
        shelf.setBook("f1", onShelf: "s1", to: true)   // already there
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1"])

        await shelf.waitForPendingWrites()
        #expect(remote.count("shelfBooks") == 1)
    }

    @Test func aBookStaysOnItsShelvesWhenReopened() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1"])]
        let (shelf, _) = await makeShelf(books: sampleBooks(), shelves: shelves)
        shelf.reopen("f1")
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1"])
        #expect(shelf.collectionIDs(containing: "f1") == ["s1"])
    }

    @Test func takingBooksOffAShelfKeepsThemInTheCollection() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2", "f3"])]
        let (shelf, _) = await makeShelf(books: sampleBooks(), shelves: shelves)
        shelf.removeBooks(["f1", "f2"], fromShelf: "s1")
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f3"])
        #expect(shelf.book(withID: "f1") != nil)
    }

    @Test func draggingABookBeforeAnotherReordersTheShelf() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2", "f3"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)

        shelf.moveBook("f3", before: "f1", onShelf: "s1")
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f3", "f1", "f2"])

        shelf.moveBook("f3", before: nil, onShelf: "s1")   // to the end
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1", "f2", "f3"])

        shelf.moveBook("f2", before: "f2", onShelf: "s1")  // onto itself: nothing
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["shelfBooks:f3,f1,f2", "shelfBooks:f1,f2,f3"])
    }

    @Test func theReorderSheetsDragHandlesMoveBooks() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2", "f3"])]
        let (shelf, _) = await makeShelf(books: sampleBooks(), shelves: shelves)

        shelf.moveBooks(onShelf: "s1", fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f2", "f3", "f1"])
        shelf.moveBooks(onShelf: "s1", fromOffsets: IndexSet(integer: 2), toOffset: 0)
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1", "f2", "f3"])
    }

    @Test func aRefusedShelfChangeIsUndone() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)
        remote.failing = ["shelfBooks"]
        shelf.moveBook("f2", before: "f1", onShelf: "s1")
        await shelf.waitForPendingWrites()
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1", "f2"])
    }

    // MARK: Order of the shelves

    @Test func shelvesMoveUpAndDownButNotPastTheEnds() async {
        let shelves = ["A", "B", "C"].map { CollectionShelf(id: $0, name: $0, bookIDs: []) }
        let (shelf, remote) = await makeShelf(shelves: shelves)

        #expect(!shelf.canMoveCollection("A", by: -1))
        #expect(!shelf.canMoveCollection("C", by: 1))
        #expect(shelf.canMoveCollection("B", by: -1))

        shelf.moveCollection("A", by: -1)   // nothing
        shelf.moveCollection("C", by: -1)
        #expect(shelf.collections.map(\.id) == ["A", "C", "B"])
        shelf.moveCollection("A", by: 1)
        #expect(shelf.collections.map(\.id) == ["C", "A", "B"])

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["shelfOrder:A,C,B", "shelfOrder:C,A,B"])
    }

    @Test func theReorderSheetsDragHandlesMoveShelves() async {
        let shelves = ["A", "B", "C"].map { CollectionShelf(id: $0, name: $0, bookIDs: []) }
        let (shelf, _) = await makeShelf(shelves: shelves)

        shelf.moveCollections(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(shelf.collections.map(\.id) == ["B", "C", "A"])
        shelf.moveCollections(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        #expect(shelf.collections.map(\.id) == ["A", "B", "C"])
    }

    @Test func aRefusedShelfMoveIsUndone() async {
        let shelves = ["A", "B"].map { CollectionShelf(id: $0, name: $0, bookIDs: []) }
        let (shelf, remote) = await makeShelf(shelves: shelves)
        remote.failing = ["shelfOrder"]
        shelf.moveCollection("B", by: -1)
        await shelf.waitForPendingWrites()
        #expect(shelf.collections.map(\.id) == ["A", "B"])
    }

    // MARK: Order of the books on a Queue shelf

    @Test func draggingOnAQueueShelfGivesEveryBookOnItAPlace() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        let before = shelf.books(on: .wantToRead).map(\.id)
        #expect(Set(before) == ["w1", "w2", "w3"])

        let last = before[2]
        shelf.moveBook(last, before: before[0], inStatus: .wantToRead)

        #expect(shelf.books(on: .wantToRead).map(\.id) == [last, before[0], before[1]])
        #expect(shelf.books(on: .wantToRead).compactMap(\.position) == [0, 1, 2])

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["bookOrder:\(last),\(before[0]),\(before[1])"])
    }

    @Test func theProgressScreensListFollowsTheQueueOrder() async {
        let books = [
            makeBook("r1", status: .currentlyReading, pages: 200, page: 150),
            makeBook("r2", status: .currentlyReading, pages: 200, page: 10),
            makeBook("r3", status: .currentlyReading, pages: 200, page: 80),
        ]
        let (shelf, _) = await makeShelf(books: books)
        let viewModel = ReadingProgressViewModel(shelf: shelf)
        #expect(viewModel.readingBooks.first?.id == "r1") // furthest along, until arranged

        shelf.moveBook("r2", before: "r1", inStatus: .currentlyReading)
        #expect(viewModel.readingBooks.map(\.id) == ["r2", "r1", "r3"])
    }

    @Test func aBookKeepsItsPlaceWhilePagesAreRecorded() async {
        let books = [
            makeBook("r1", status: .currentlyReading, pages: 200, page: 150),
            makeBook("r2", status: .currentlyReading, pages: 200, page: 10),
        ]
        let (shelf, _) = await makeShelf(books: books)
        shelf.moveBook("r2", before: "r1", inStatus: .currentlyReading)

        shelf.recordPage(20, for: "r2")
        shelf.recordPage(190, for: "r1")
        #expect(shelf.books(on: .currentlyReading).map(\.id) == ["r2", "r1"])
    }

    @Test func aBookThatMovesShelfFallsToTheEndOfTheNewOne() async {
        let (shelf, _) = await makeShelf(books: sampleBooks())
        shelf.moveBook("w3", before: "w1", inStatus: .wantToRead)

        shelf.setStatus(.wantToRead, for: "r1")
        let order = shelf.books(on: .wantToRead).map(\.id)
        #expect(order.last == "r1")
        #expect(shelf.book(withID: "r1")?.position == nil)
        #expect(Array(order.prefix(3)) == ["w3", "w1", "w2"])
    }

    @Test func aNewBookGoesToTheFrontOfItsQueueShelf() async throws {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        let before = shelf.books(on: .wantToRead).map(\.id)
        let added = try shelf.addBook(draft("Fresh"))

        #expect(shelf.books(on: .wantToRead).map(\.id) == [added.id] + before)
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["insert:\(added.id)", "bookOrder:\(added.id)"])
    }

    @Test func aNewBookGoesInFrontOfBooksTheReaderHasArranged() async throws {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        shelf.moveBook("w3", before: "w1", inStatus: .wantToRead)
        await shelf.waitForPendingWrites()
        remote.calls = []

        let added = try shelf.addBook(draft("Fresh"))
        let order = shelf.books(on: .wantToRead).map(\.id)
        #expect(order.first == added.id)
        #expect(Array(order.dropFirst().prefix(3)) == ["w3", "w1", "w2"])
        #expect(shelf.books(on: .wantToRead).compactMap(\.position) == [0, 1, 2, 3])
    }

    @Test func aNewBookGoesToTheFrontOfCurrentlyReading() async throws {
        let (shelf, _) = await makeShelf(books: sampleBooks())
        let reading = try shelf.addBook(draft("Now", status: .currentlyReading))
        #expect(shelf.books(on: .currentlyReading).first?.id == reading.id)
    }

    // MARK: Currently Reading: whatever starts being read goes to the front

    private func readingShelf() async -> (BookshelfViewModel, FakeRemote) {
        await makeShelf(books: [
            makeBook("r1", status: .currentlyReading, pages: 200, page: 150),
            makeBook("r2", status: .currentlyReading, pages: 200, page: 100),
            makeBook("w1"), makeBook("f1", status: .finished, pages: 100, page: 100),
        ])
    }

    @Test func startingABookPutsItFirstOnCurrentlyReading() async {
        let (shelf, remote) = await readingShelf()
        shelf.setStatus(.currentlyReading, for: "w1")
        #expect(shelf.books(on: .currentlyReading).map(\.id) == ["w1", "r1", "r2"])

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["update:w1", "bookOrder:w1"])
    }

    @Test func startingABookPutsItInFrontOfBooksTheReaderArranged() async {
        let (shelf, _) = await readingShelf()
        shelf.moveBook("r2", before: "r1", inStatus: .currentlyReading)
        shelf.setStatus(.currentlyReading, for: "w1")
        #expect(shelf.books(on: .currentlyReading).map(\.id) == ["w1", "r2", "r1"])
    }

    @Test func recordingAPageOnAWaitingBookStartsItAtTheFront() async {
        let (shelf, _) = await readingShelf()
        shelf.recordPage(10, for: "w1")
        #expect(shelf.books(on: .currentlyReading).first?.id == "w1")
    }

    @Test func readingAFinishedBookAgainPutsItFirst() async {
        let (shelf, _) = await readingShelf()
        shelf.setStatus(.currentlyReading, for: "f1")
        #expect(shelf.books(on: .currentlyReading).first?.id == "f1")
    }

    @Test func draggingABookOntoCurrentlyReadingPlacesItWhereItWasDropped() async {
        let (shelf, _) = await readingShelf()
        let model = MyBooksViewModel(shelf: shelf)
        model.reorder("w1", before: "r2", inQueue: .currentlyReading)
        #expect(shelf.books(on: .currentlyReading).map(\.id) == ["r1", "w1", "r2"])
    }

    @Test func aBookKeepsItsPlaceWhenItsPageChangesAgain() async {
        let (shelf, _) = await readingShelf()
        shelf.setStatus(.currentlyReading, for: "w1")
        shelf.recordPage(5, for: "w1")
        shelf.recordPage(6, for: "w1")
        #expect(shelf.books(on: .currentlyReading).first?.id == "w1")
    }

    // MARK: Date finished

    private func day(_ daysAgo: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -daysAgo, to: Calendar.current.startOfDay(for: .now))!
    }

    @Test func aBookFinishedOnAnEarlierDayRecordsThatDay() async {
        let (shelf, remote) = await readingShelf()
        shelf.setStatus(.finished, for: "r1", rating: 4, finishedOn: day(10))
        #expect(shelf.book(withID: "r1")?.dateFinished == day(10))
        #expect(shelf.book(withID: "r1")?.rating == 4)
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["update:r1"])
    }

    @Test func aFinishDateInTheFutureBecomesToday() async {
        let (shelf, _) = await readingShelf()
        shelf.setStatus(.finished, for: "r1", finishedOn: day(-30))
        #expect(shelf.book(withID: "r1")?.dateFinished == day(0))
    }

    @Test func theFinishedShelfStartsInOrderOfDateFinished() async {
        let (shelf, _) = await readingShelf()
        shelf.setStatus(.finished, for: "r1", finishedOn: day(20))
        shelf.setStatus(.finished, for: "r2", finishedOn: day(2))
        shelf.setStatus(.finished, for: "w1", finishedOn: day(9))
        // A book with no date (f1) comes after the dated ones.
        #expect(shelf.books(on: .finished).map(\.id) == ["r2", "w1", "r1", "f1"])
    }

    @Test func changingTheDateReordersTheFinishedShelf() async {
        let (shelf, remote) = await readingShelf()
        shelf.setStatus(.finished, for: "r1", finishedOn: day(1))
        shelf.setStatus(.finished, for: "r2", finishedOn: day(5))
        #expect(shelf.books(on: .finished).map(\.id) == ["r1", "r2", "f1"])
        await shelf.waitForPendingWrites()
        remote.calls = []

        shelf.setDateFinished(day(8), for: "r1")
        #expect(shelf.book(withID: "r1")?.dateFinished == day(8))
        #expect(shelf.books(on: .finished).map(\.id) == ["r2", "r1", "f1"])
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["update:r1"])
    }

    @Test func changingTheDateToTheSameDayOrOnAnUnfinishedBookDoesNothing() async {
        let (shelf, remote) = await readingShelf()
        shelf.setStatus(.finished, for: "r1", finishedOn: day(3))
        await shelf.waitForPendingWrites()
        remote.calls = []

        shelf.setDateFinished(day(3), for: "r1")
        shelf.setDateFinished(day(3), for: "w1")
        await shelf.waitForPendingWrites()
        #expect(remote.calls.isEmpty)
        #expect(shelf.book(withID: "w1")?.dateFinished == nil)
    }

    @Test func aFinishDateNeverFallsBeforeTheStartDate() {
        var book = makeBook("x", status: .currentlyReading, pages: 100, page: 10)
        let today = Calendar.current.startOfDay(for: .now)
        book.dateStarted = today
        book.move(to: .finished, finishedOn: Calendar.current.date(byAdding: .day, value: -5, to: today), today: today)
        #expect(book.dateStarted == book.dateFinished)

        book.setDateFinished(Calendar.current.date(byAdding: .day, value: -9, to: today)!, today: today)
        #expect(book.dateStarted == book.dateFinished)
    }

    @Test func aBookAddedAsFinishedOnAPastDayFallsInByThatDay() async throws {
        var a = makeBook("a", status: .finished, pages: 100, page: 100)
        var b = makeBook("b", status: .finished, pages: 100, page: 100)
        a.dateFinished = day(30)
        b.dateFinished = day(60)
        let (shelf, _) = await makeShelf(books: [a, b])
        var old = draft("Old favorite", status: .finished)
        old.dateFinished = day(400)
        let added = try shelf.addBook(old)

        #expect(shelf.book(withID: added.id)?.dateFinished == day(400))
        #expect(shelf.books(on: .finished).last?.id == added.id)
        #expect(shelf.book(withID: added.id)?.position == nil)
    }

    @Test func aNewFinishedBookWithNoDateIsFinishedToday() throws {
        let shelf = BookshelfViewModel()
        let book = try shelf.addBook(draft("Done", status: .finished))
        #expect(book.dateFinished == day(0))
    }

    @Test func thePastYearDecidesWhichGoalABookCountsFor() async {
        let (shelf, _) = await readingShelf()
        let before = shelf.goal.booksFinished
        shelf.setStatus(.finished, for: "r1", finishedOn: day(800))
        #expect(shelf.goal.booksFinished == before)
        shelf.setDateFinished(day(0), for: "r1")
        #expect(shelf.goal.booksFinished == before + 1)
    }

    // MARK: Sorting the Finished shelf

    private func finishedShelfModel() async -> MyBooksViewModel {
        var a = makeBook("a", status: .finished, pages: 100, page: 100, rating: 3)
        var b = makeBook("b", status: .finished, pages: 100, page: 100, rating: 5)
        var c = makeBook("c", status: .finished, pages: 100, page: 100)
        var d = makeBook("d", status: .finished, pages: 100, page: 100, rating: 5)
        a.dateFinished = day(5); b.dateFinished = day(30); c.dateFinished = day(1); d.dateFinished = day(10)
        let (shelf, _) = await makeShelf(books: [a, b, c, d, makeBook("w1"), makeBook("w2")])
        return MyBooksViewModel(shelf: shelf)
    }

    private func finishedIDs(_ model: MyBooksViewModel) -> [Book.ID] {
        model.sections.first { $0.status == .finished }?.books.map(\.id) ?? []
    }

    @Test func theFinishedShelfIsByDateFinishedToBeginWith() async {
        let model = await finishedShelfModel()
        #expect(finishedIDs(model) == ["c", "a", "d", "b"])
    }

    @Test func sortByDateFinishedPutsTheNewestFirst() async {
        let model = await finishedShelfModel()
        model.setSortOrder(.title, for: .status(.finished))
        model.setSortOrder(.dateFinished, for: .status(.finished))
        #expect(finishedIDs(model) == ["c", "a", "d", "b"])
    }

    @Test func sortByRatingPutsTheBestFirstAndUnratedLast() async {
        let model = await finishedShelfModel()
        model.setSortOrder(.rating, for: .status(.finished))
        #expect(finishedIDs(model) == ["d", "b", "a", "c"])   // 5 (newer), 5, 3, unrated
    }

    @Test func eachShelfOffersOnlyItsOwnSorts() {
        #expect(ShelfSortOrder.options(for: .status(.wantToRead)) == [.relevance, .author, .title])
        #expect(ShelfSortOrder.options(for: .status(.currentlyReading)) == [.relevance, .author, .title, .progress])
        #expect(ShelfSortOrder.options(for: .status(.finished)) == [.relevance, .author, .title, .rating, .dateFinished])
        #expect(ShelfSortOrder.options(for: .collection("any")) == [.relevance, .author, .title, .rating, .dateFinished])
        #expect(ShelfSortOrder.general == [.relevance, .author, .title])
    }

    @Test func aShelfIgnoresASortItDoesNotOffer() async {
        let model = await finishedShelfModel()
        model.setSortOrder(.rating, for: .status(.wantToRead))
        model.setSortOrder(.progress, for: .status(.finished))
        #expect(model.sortOrder(for: .status(.wantToRead)) == .relevance)
        #expect(model.sortOrder(for: .status(.finished)) == .relevance)
    }

    @Test func sortingOneShelfLeavesTheOthersAlone() async {
        let model = await finishedShelfModel()
        let before = model.sections.first { $0.status == .wantToRead }?.books.map(\.id)
        model.setSortOrder(.rating, for: .status(.finished))
        #expect(model.sections.first { $0.status == .wantToRead }?.books.map(\.id) == before)
        #expect(model.sortOrder(for: .status(.wantToRead)) == .relevance)
    }

    @Test func currentlyReadingCanBeSortedByProgress() async {
        let (shelf, _) = await makeShelf(books: [
            makeBook("a", status: .currentlyReading, pages: 100, page: 20),
            makeBook("b", status: .currentlyReading, pages: 100, page: 90),
            makeBook("c", status: .currentlyReading, pages: 100, page: 50),
        ])
        let model = MyBooksViewModel(shelf: shelf)
        model.setSortOrder(.progress, for: .status(.currentlyReading))
        #expect(model.sections.first { $0.status == .currentlyReading }?.books.map(\.id) == ["b", "c", "a"])
        model.setSortOrder(.title, for: .status(.currentlyReading))
        #expect(model.sections.first { $0.status == .currentlyReading }?.books.map(\.id) == ["a", "b", "c"])
    }

    @Test func authorAndTitleSortsWorkOnAWantToReadShelf() async {
        var x = makeBook("x"); x.title = "Zebra"; x.author = "Adams"
        var y = makeBook("y"); y.title = "Apple"; y.author = "Young"
        let (shelf, _) = await makeShelf(books: [x, y])
        let model = MyBooksViewModel(shelf: shelf)
        model.setSortOrder(.title, for: .status(.wantToRead))
        #expect(model.sections.first { $0.status == .wantToRead }?.books.map(\.id) == ["y", "x"])
        model.setSortOrder(.author, for: .status(.wantToRead))
        #expect(model.sections.first { $0.status == .wantToRead }?.books.map(\.id) == ["x", "y"])
        model.setSortOrder(.relevance, for: .status(.wantToRead))
        #expect(model.sortOrder(for: .status(.wantToRead)) == .relevance)
    }

    @Test func aCollectionShelfSortsByRatingDateTitleAndAuthorWithoutChangingItsManualOrder() async {
        var a = makeBook("a", status: .finished, pages: 100, page: 100, rating: 2)
        var b = makeBook("b", status: .finished, pages: 100, page: 100, rating: 5)
        var c = makeBook("c", status: .finished, pages: 100, page: 100, rating: 4)
        a.dateFinished = day(1); b.dateFinished = day(50); c.dateFinished = day(10)
        a.title = "Charlie"; b.title = "Alpha"; c.title = "Bravo"
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["a", "b", "c"])]
        let (shelf, _) = await makeShelf(books: [a, b, c], shelves: shelves)
        let model = MyBooksViewModel(shelf: shelf)
        model.mode = .collection
        let kind = ShelfSection.Kind.collection("s1")
        func ids() -> [Book.ID] { model.sections.first?.books.map(\.id) ?? [] }

        #expect(ids() == ["a", "b", "c"])
        model.setSortOrder(.rating, for: kind);       #expect(ids() == ["b", "c", "a"])
        model.setSortOrder(.dateFinished, for: kind); #expect(ids() == ["a", "c", "b"])
        model.setSortOrder(.title, for: kind);        #expect(ids() == ["b", "c", "a"])
        model.setSortOrder(.relevance, for: kind);    #expect(ids() == ["a", "b", "c"])
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["a", "b", "c"])
    }

    @Test func theButtonAtTheTopSortsEveryShelfOnThePage() async {
        let model = await finishedShelfModel()
        model.setSortOrderForAll(.title)
        for section in model.sections {
            #expect(model.sortOrder(for: section.kind) == .title)
        }
        #expect(model.commonSortOrder == .title)

        model.setSortOrder(.rating, for: .status(.finished))
        #expect(model.commonSortOrder == nil)         // the shelves no longer agree

        model.setSortOrderForAll(.relevance)
        #expect(model.commonSortOrder == .relevance)
        model.setSortOrderForAll(.rating)             // not a general sort: ignored
        #expect(model.commonSortOrder == .relevance)
    }

    @Test func theTopButtonOnTheCollectionPageSortsEveryCollectionShelf() async {
        let shelves = [
            CollectionShelf(id: "s1", name: "One", bookIDs: []),
            CollectionShelf(id: "s2", name: "Two", bookIDs: []),
        ]
        let (shelf, _) = await makeShelf(shelves: shelves)
        let model = MyBooksViewModel(shelf: shelf)
        model.mode = .collection
        model.setSortOrderForAll(.author)
        #expect(model.sortOrder(for: .collection("s1")) == .author)
        #expect(model.sortOrder(for: .collection("s2")) == .author)
        #expect(model.sortOrder(for: .status(.finished)) == .relevance)   // the Queue page is separate
        #expect(model.commonSortOrder == .author)
    }

    @Test func arrangingTheFinishedShelfByHandOverridesTheDateOrder() async {
        let model = await finishedShelfModel()
        model.setSortOrder(.rating, for: .status(.finished))
        _ = model.reorder("b", before: "c", inQueue: .finished)
        #expect(model.sortOrder(for: .status(.finished)) == .relevance)
        #expect(finishedIDs(model).first == "b")
        #expect(finishedIDs(model).prefix(2) == ["b", "c"])
    }

    @Test func aRefusedOrderLeavesTheNewBookSavedWithoutAPlace() async throws {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        remote.failing = ["bookOrder"]
        let added = try shelf.addBook(draft("Fresh"))
        await shelf.waitForPendingWrites()
        #expect(shelf.book(withID: added.id) != nil)
        #expect(shelf.book(withID: added.id)?.position == nil)
    }

    // MARK: Adding to a Collection shelf from the Collection tab

    @Test func addingBooksToAShelfMarksUnfinishedOnesFinishedFirst() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)

        let result = shelf.addBooks(["w1", "f2", "r1"], toShelf: "s1")
        #expect(result.added == 3)
        #expect(result.markedFinished == 2)
        #expect(shelf.book(withID: "w1")?.status == .finished)
        #expect(shelf.book(withID: "r1")?.status == .finished)
        #expect(shelf.book(withID: "r1")?.currentPage == 200)
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1", "w1", "f2", "r1"])  // at the end, in the order picked

        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["update:w1", "update:r1", "shelfBooks:f1,w1,f2,r1"])
    }

    @Test func addingBooksSkipsOnesAlreadyThereAndRepeats() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)

        let result = shelf.addBooks(["f1", "f2", "f2", "nope"], toShelf: "s1")
        #expect(result.added == 1)
        #expect(result.markedFinished == 0)
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1", "f2"])
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["shelfBooks:f1,f2"])

        remote.calls = []
        #expect(shelf.addBooks(["f1"], toShelf: "s1").added == 0)
        #expect(shelf.addBooks(["f2"], toShelf: "missing").added == 0)
        await shelf.waitForPendingWrites()
        #expect(remote.calls.isEmpty)
    }

    @Test func aRefusedAddLeavesTheShelfAloneButKeepsWhatWasAlreadySaved() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1"])]
        let (shelf, remote) = await makeShelf(books: sampleBooks(), shelves: shelves)
        remote.failing = ["shelfBooks"]

        shelf.addBooks(["w1"], toShelf: "s1")
        await shelf.waitForPendingWrites()
        #expect(shelf.collection(withID: "s1")?.bookIDs == ["f1"])
        // The book's own change was saved before the shelf change was refused, so it stays finished.
        #expect(shelf.book(withID: "w1")?.status == .finished)
        #expect(shelf.saveError != nil)
    }

    @Test func theQueueSheetsDragHandlesReorderToo() async {
        let (shelf, _) = await makeShelf(books: sampleBooks())
        let start = shelf.books(on: .wantToRead).map(\.id)
        shelf.moveBooks(inStatus: .wantToRead, fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(shelf.books(on: .wantToRead).map(\.id) == [start[1], start[2], start[0]])
    }

    @Test func aRefusedQueueOrderIsUndone() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        let start = shelf.books(on: .wantToRead).map(\.id)
        remote.failing = ["bookOrder"]
        shelf.moveBook(start[2], before: start[0], inStatus: .wantToRead)
        await shelf.waitForPendingWrites()

        #expect(shelf.books(on: .wantToRead).map(\.id) == start)
        #expect(shelf.books(on: .wantToRead).allSatisfy { $0.position == nil })
    }

    // MARK: Counts

    @Test func theSummaryCountsEachShelf() async {
        let (shelf, _) = await makeShelf(books: sampleBooks())
        let summary = shelf.summary
        #expect(summary.totalBooks == 7)
        #expect(summary.finished == 3)
        #expect(summary.currentlyReading == 1)
        #expect(summary.wantToRead == 3)
        #expect(summary.pagesInProgress == 150)
    }

    // MARK: Starting a new account

    @Test func theSampleShelfIsOneBatchOf21Books() async throws {
        let (shelf, remote) = await makeShelf()
        try await shelf.startWithSampleShelf()

        #expect(shelf.books.count == 21)
        #expect(remote.inserted.count == 1)
        #expect(remote.inserted.first?.count == 21)
        #expect(remote.calls.first?.hasSuffix(":ignoring") == true)
        #expect(shelf.collections.isEmpty)
    }

    @Test func aFailedSampleShelfLeavesTheShelfEmpty() async {
        let (shelf, remote) = await makeShelf()
        remote.failing = ["insert"]
        await #expect(throws: FakeFailure.self) { try await shelf.startWithSampleShelf() }
        #expect(shelf.books.isEmpty)
    }

    // MARK: Loading, the offline copy and signing out

    @Test func signingInLoadsTheShelfFromTheServerAndSavesACopy() async {
        let remote = FakeRemote()
        var stored = Bookshelf.empty()
        stored.books = sampleBooks()
        remote.stored = stored
        let cache = InMemoryBookshelfRepository()

        let shelf = BookshelfViewModel(remote: remote, cache: { _ in cache })
        await shelf.load(for: "u")

        #expect(shelf.books.count == 7)
        #expect(!shelf.isShowingSavedCopy)
        #expect(cache.load()?.books.count == 7)
    }

    @Test func offlineTheSavedCopyIsShown() async {
        let remote = FakeRemote()
        remote.fetchFails = true
        var saved = Bookshelf.empty()
        saved.books = sampleBooks()
        let cache = InMemoryBookshelfRepository(saved)

        let shelf = BookshelfViewModel(remote: remote, cache: { _ in cache })
        await shelf.load(for: "u")

        #expect(shelf.books.count == 7)
        #expect(shelf.isShowingSavedCopy)
        #expect(shelf.loadError == nil)

        // Back online, "Try again" replaces it with the server's version.
        remote.fetchFails = false
        remote.stored = Bookshelf.empty()
        await shelf.retryLoad()
        #expect(shelf.books.isEmpty)
        #expect(!shelf.isShowingSavedCopy)
    }

    @Test func offlineWithNoSavedCopySaysSo() async {
        let remote = FakeRemote()
        remote.fetchFails = true
        let shelf = BookshelfViewModel(remote: remote, cache: { _ in InMemoryBookshelfRepository() })
        await shelf.load(for: "u")

        #expect(shelf.books.isEmpty)
        #expect(shelf.loadError != nil)
    }

    @Test func changesWhileOfflineAreUndoneRatherThanLost() async {
        let remote = FakeRemote()
        remote.fetchFails = true
        var saved = Bookshelf.empty()
        saved.books = sampleBooks()
        let shelf = BookshelfViewModel(remote: remote, cache: { _ in InMemoryBookshelfRepository(saved) })
        await shelf.load(for: "u")

        remote.failing = ["update"]
        shelf.recordPage(120, for: "r1")
        await shelf.waitForPendingWrites()
        #expect(shelf.book(withID: "r1")?.currentPage == 50)
        #expect(shelf.saveError != nil)
    }

    @Test func signingOutClearsTheShelfAndErasesTheSavedCopy() async {
        let remote = FakeRemote()
        var stored = Bookshelf.empty()
        stored.books = sampleBooks()
        remote.stored = stored
        let cache = InMemoryBookshelfRepository()

        let shelf = BookshelfViewModel(remote: remote, cache: { _ in cache })
        await shelf.load(for: "u")
        shelf.clearLocalShelf()

        #expect(shelf.books.isEmpty)
        #expect(cache.load() == nil)
    }

    @Test func aSlowAnswerForTheLastAccountDoesNotLandOnTheNextOne() async {
        let (shelf, remote) = await makeShelf(books: sampleBooks())
        remote.failing = ["update"]
        shelf.recordPage(80, for: "r1")
        shelf.clearLocalShelf()          // signed out before the request finished
        await settle()

        #expect(shelf.books.isEmpty)
        #expect(shelf.saveError == nil)
    }

    @Test func theLocalOnlyShelfNeverTalksToAServer() throws {
        let shelf = BookshelfViewModel()
        let book = try shelf.addBook(draft())
        shelf.recordPage(10, for: book.id)
        #expect(shelf.book(withID: book.id)?.currentPage == 10)
        #expect(shelf.saveError == nil)
    }

    @Test func draggingOnASortedCollectionShelfSwitchesItBackToMyOrder() async {
        let shelves = [CollectionShelf(id: "s1", name: "Favorites", bookIDs: ["f1", "f2", "f3"])]
        let (shelf, _) = await makeShelf(books: sampleBooks(), shelves: shelves)
        let model = MyBooksViewModel(shelf: shelf)
        model.mode = .collection
        model.setSortOrder(.title, for: .collection("s1"))
        model.reorder("f3", before: "f1", in: "s1")
        #expect(model.sortOrder(for: .collection("s1")) == .relevance)
        #expect(model.sections.first?.books.map(\.id) == ["f3", "f1", "f2"])
    }

    // MARK: Progress screen: finishing at 100%

    private func progressModel() async -> (ReadingProgressViewModel, BookshelfViewModel, FakeRemote) {
        let (shelf, remote) = await makeShelf(books: [makeBook("r1", status: .currentlyReading, pages: 100, page: 40)])
        return (ReadingProgressViewModel(shelf: shelf), shelf, remote)
    }

    @Test func savingAMiddlePageJustSavesIt() async {
        let (model, shelf, _) = await progressModel()
        let book = shelf.book(withID: "r1")!
        model.setDraftPage(60, for: book)
        model.saveDraft(for: book)
        #expect(shelf.book(withID: "r1")?.currentPage == 60)
        #expect(model.finishingID == nil)
    }

    @Test func takingTheBookmarkToTheLastPageAsksBeforeFinishing() async {
        let (model, shelf, remote) = await progressModel()
        let book = shelf.book(withID: "r1")!
        model.setDraftPage(100, for: book)
        #expect(model.isAtLastPage(book))
        model.saveDraft(for: book)

        #expect(model.finishingID == "r1")
        #expect(shelf.book(withID: "r1")?.status == .currentlyReading)   // nothing finished yet
        await shelf.waitForPendingWrites()
        #expect(remote.calls.isEmpty)
    }

    @Test func plus25ThatReachesTheEndAsksBeforeFinishing() async {
        let (model, shelf, _) = await progressModel()
        let book = shelf.book(withID: "r1")!
        model.setDraftPage(90, for: book)
        model.addPages(to: book)
        #expect(model.finishingID == "r1")
        #expect(shelf.book(withID: "r1")?.status == .currentlyReading)
    }

    @Test func plus25ShortOfTheEndJustSavesThePage() async {
        let (model, shelf, _) = await progressModel()
        model.addPages(to: shelf.book(withID: "r1")!)
        #expect(shelf.book(withID: "r1")?.currentPage == 65)
        #expect(model.finishingID == nil)
    }

    @Test func finishingFromThePromptSavesTheRatingAndTheDate() async {
        let (model, shelf, remote) = await progressModel()
        let book = shelf.book(withID: "r1")!
        model.setDraftPage(100, for: book)
        model.saveDraft(for: book)
        model.pendingRating = 4
        model.pendingFinishDate = day(6)
        model.finish(book)

        let done = shelf.book(withID: "r1")
        #expect(done?.status == .finished)
        #expect(done?.rating == 4)
        #expect(done?.dateFinished == day(6))
        #expect(done?.currentPage == 100)
        await shelf.waitForPendingWrites()
        #expect(remote.calls == ["update:r1"])
    }

    @Test func notYetPutsTheBookmarkBack() async {
        let (model, shelf, _) = await progressModel()
        let book = shelf.book(withID: "r1")!
        model.setDraftPage(100, for: book)
        model.saveDraft(for: book)
        model.cancelFinishing()

        #expect(model.finishingID == nil)
        #expect(model.draftPage(for: book) == 40)
        #expect(shelf.book(withID: "r1")?.status == .currentlyReading)
    }

    @Test func eachNewFinishPromptStartsOnToday() async {
        let (model, shelf, _) = await progressModel()
        let book = shelf.book(withID: "r1")!
        model.pendingFinishDate = day(30)
        model.beginFinishing(book)
        #expect(Calendar.current.isDateInToday(model.pendingFinishDate))
        #expect(model.pendingRating == 0)
    }

    // MARK: The card's sentence

    @Test func theCardSaysTheActualDayAFinishedBookWasFinished() async {
        var book = makeBook("x", status: .finished, pages: 100, page: 100, rating: 4)
        book.dateFinished = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 14))
        let (shelf, _) = await makeShelf(books: [book])
        let deck = BookDeckViewModel(shelf: shelf, request: DeckRequest(title: "Finished", bookIDs: ["x"], startID: "x"))
        let sentence = deck.statusSentence(for: book)
        #expect(sentence.contains("December 14, 2026"))
        #expect(!sentence.contains("Finished in"))
        #expect(sentence.contains("rated"))
    }

    @Test func aFinishedBookWithNoDateJustSaysFinished() async {
        let book = makeBook("x", status: .finished, pages: 100, page: 100)
        let (shelf, _) = await makeShelf(books: [book])
        let deck = BookDeckViewModel(shelf: shelf, request: DeckRequest(title: "Finished", bookIDs: ["x"], startID: "x"))
        #expect(deck.statusSentence(for: book).hasPrefix("Finished."))
    }
}
