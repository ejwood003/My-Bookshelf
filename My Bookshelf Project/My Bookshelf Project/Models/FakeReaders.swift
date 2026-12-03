import Foundation

/// Made-up readers for the prototype's Friends tab, built from the sample books so their covers
/// are real. None of this is stored anywhere; it comes back fresh every launch.
enum FakeReaders {
    /// Friends the signed-in reader starts with.
    static let initialFriends: Set<Reader.ID> = ["maria", "alex_reads", "priya"]
    /// Requests waiting for the reader to answer.
    static let initialIncoming: Set<Reader.ID> = ["tomas_b", "jules"]
    /// Requests the reader has sent and is waiting on.
    static let initialOutgoing: Set<Reader.ID> = ["samir"]

    /// Everyone, without their shelves.
    static var directory: [Reader] { entries.map(\.reader) }

    /// One person's shelves, as the Friends tab shows them after opening them.
    static func shelves(of username: String) -> ReaderShelves {
        entries.first { $0.reader.username == username }?.shelves ?? ReaderShelves(books: [], collections: [])
    }

    struct Entry {
        let reader: Reader
        let shelves: ReaderShelves
    }

    private static let entries: [Entry] = [
        make("maria", isPublic: false, [
            reading("overstory", page: 180),
            finished("station-eleven", stars: 5, daysAgo: 20, review: "Quiet, strange and weirdly comforting. I read the last third in one sitting."),
            finished("circe", stars: 5, daysAgo: 45, review: "Madeline Miller makes an old myth feel brand new."),
            finished("hail-mary", stars: 5, daysAgo: 70),
            finished("anxious-people", stars: 4, daysAgo: 95, review: "Funny first, then suddenly very kind."),
            finished("remains-day", stars: 4, daysAgo: 120, review: "Slow, precise and heartbreaking. The last chapter stayed with me for days."),
            finished("night-circus", stars: 3, daysAgo: 150),
            waiting("piranesi"),
            waiting("klara"),
        ], shelves: [
            ("Favorites", ["station-eleven", "circe", "hail-mary"]),
            ("Book club", ["remains-day", "anxious-people"]),
        ]),
        make("alex_reads", isPublic: true, [
            reading("sweetgrass", page: 150),
            finished("hobbit", stars: 5, daysAgo: 12, review: "Still the coziest adventure there is."),
            finished("thinking-systems", stars: 5, daysAgo: 40, review: "Changed how I look at problems at work."),
            finished("never-let-me-go", stars: 5, daysAgo: 66, review: "Devastating in the quietest way."),
            finished("midnight-library", stars: 4, daysAgo: 88),
            finished("educated", stars: 4, daysAgo: 130),
            waiting("tomorrow"),
            waiting("cerulean-sea"),
        ], shelves: [
            ("Comfort reads", ["hobbit", "midnight-library"]),
            ("Brainy", ["thinking-systems", "educated"]),
        ]),
        make("priya", isPublic: false, [
            reading("gentleman-moscow", page: 200),
            finished("circe", stars: 5, daysAgo: 30, review: "I've read it twice and I'd read it again."),
            finished("convenience-store", stars: 4, daysAgo: 60, review: "Short, sharp and funny."),
            finished("cerulean-sea", stars: 4, daysAgo: 110),
            waiting("sea-tranquility"),
        ], shelves: []),
        make("tomas_b", isPublic: false, [
            finished("hail-mary", stars: 5, daysAgo: 25),
            waiting("tomorrow"),
        ], shelves: []),
        make("jules", isPublic: true, [
            reading("klara", page: 90),
            finished("thursday-club", stars: 4, daysAgo: 18, review: "Cozy mystery perfection."),
            finished("tomorrow", stars: 5, daysAgo: 52, review: "I cried on a plane and didn't even mind."),
            waiting("educated"),
        ], shelves: [
            ("Cozy mysteries", ["thursday-club"]),
        ]),
        make("sam_w", isPublic: false, [
            finished("educated", stars: 4, daysAgo: 40),
        ], shelves: []),
        make("samantha", isPublic: true, [
            finished("piranesi", stars: 5, daysAgo: 15, review: "Strange and wonderful. Go in knowing as little as you can."),
            finished("sea-tranquility", stars: 4, daysAgo: 48),
            finished("circe", stars: 5, daysAgo: 80),
            reading("klara", page: 40),
        ], shelves: [
            ("Strange and beautiful", ["piranesi", "sea-tranquility"]),
        ]),
        make("samir", isPublic: false, [
            finished("night-circus", stars: 4, daysAgo: 33),
        ], shelves: []),
    ]

    // MARK: Building a reader

    private struct Pick {
        let id: String
        let status: ReadingStatus
        var page = 0
        var stars: Int?
        var daysAgo = 0
        var review: String?
    }

    private static func reading(_ id: String, page: Int) -> Pick {
        Pick(id: id, status: .currentlyReading, page: page)
    }

    private static func waiting(_ id: String) -> Pick {
        Pick(id: id, status: .wantToRead)
    }

    private static func finished(_ id: String, stars: Int, daysAgo: Int, review: String? = nil) -> Pick {
        Pick(id: id, status: .finished, stars: stars, daysAgo: daysAgo, review: review)
    }

    private static func make(
        _ username: String,
        isPublic: Bool,
        _ picks: [Pick],
        shelves: [(name: String, bookIDs: [Book.ID])]
    ) -> Entry {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let base = Dictionary(uniqueKeysWithValues: SeedData.makeBookshelf().books.map { ($0.id, $0) })

        let books: [Book] = picks.compactMap { pick in
            guard var book = base[pick.id] else { return nil }
            // Start from a clean, unstarted copy, then move it where this reader keeps it.
            book.move(to: .wantToRead, today: today)
            book.rating = nil
            book.review = nil

            switch pick.status {
            case .wantToRead:
                break
            case .currentlyReading:
                book.move(to: .currentlyReading, today: today)
                book.currentPage = min(pick.page, book.pageCount)
            case .finished:
                let finishedOn = calendar.date(byAdding: .day, value: -pick.daysAgo, to: today) ?? today
                book.move(to: .finished, rating: pick.stars, today: finishedOn)
                book.review = pick.review
            }
            return book
        }

        let collections = shelves.map { shelf in
            CollectionShelf(id: "\(username)-\(shelf.name)", name: shelf.name, bookIDs: shelf.bookIDs)
        }
        return Entry(
            reader: Reader(userID: "demo-\(username)", username: username, isPublic: isPublic),
            shelves: ReaderShelves(books: books, collections: collections)
        )
    }
}

/// What the "demo" account (anyone who signs in rather than creating an account) starts with:
/// the sample shelf plus a couple of Collection shelves and reviews, so the Collection tab has
/// something to show.
enum DemoAccount {
    static let shelves: [(name: String, bookIDs: [Book.ID])] = [
        ("Favorites", ["hail-mary", "circe", "station-eleven", "never-let-me-go"]),
        ("Book club", ["night-circus", "anxious-people"]),
    ]

    static let reviews: [Book.ID: String] = [
        "circe": "Madeline Miller makes an old myth feel brand new. I couldn't put it down.",
        "station-eleven": "Quiet, sad and weirdly comforting. I read it twice in the same week.",
    ]
}
