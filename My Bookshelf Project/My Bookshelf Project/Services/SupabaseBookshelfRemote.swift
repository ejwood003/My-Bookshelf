import Foundation
import Supabase

// The shapes sent to and from the database. They are `nonisolated` because the project's
// default isolation is the main actor, and the Supabase client encodes and decodes off it.

/// One row of `books`. Fields that are empty are sent as an explicit null, so clearing a
/// date or a review on the phone clears it on the server too.
nonisolated private struct BookRow: Codable, Sendable {
    let userID: UUID
    let id: String
    let title: String
    let author: String
    let genre: String
    let pageCount: Int
    let status: String
    let currentPage: Int
    let blurb: String
    let moods: [String]
    let coverPalette: String
    let coverImageURL: String?
    let dateAdded: Date
    let dateStarted: Date?
    let dateFinished: Date?
    let rating: Int?
    let review: String?
    let lastSkippedAt: Date?
    let pageBeforeFinishing: Int?
    let position: Int?

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case id, title, author, genre
        case pageCount = "page_count"
        case status
        case currentPage = "current_page"
        case blurb, moods
        case coverPalette = "cover_palette"
        case coverImageURL = "cover_image_url"
        case dateAdded = "date_added"
        case dateStarted = "date_started"
        case dateFinished = "date_finished"
        case rating, review
        case lastSkippedAt = "last_skipped_at"
        case pageBeforeFinishing = "page_before_finishing"
        case position
    }

    init(_ book: Book, userID: UUID) {
        self.userID = userID
        id = book.id
        title = book.title
        author = book.author
        genre = book.genre
        pageCount = book.pageCount
        status = book.status.rawValue
        currentPage = book.currentPage
        blurb = book.blurb
        moods = book.moods
        coverPalette = book.coverPalette.rawValue
        coverImageURL = book.coverImageURL?.absoluteString
        dateAdded = book.dateAdded
        dateStarted = book.dateStarted
        dateFinished = book.dateFinished
        rating = book.rating
        review = book.review
        lastSkippedAt = book.lastSkippedAt
        pageBeforeFinishing = book.pageBeforeFinishing
        position = book.position
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userID, forKey: .userID)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(author, forKey: .author)
        try container.encode(genre, forKey: .genre)
        try container.encode(pageCount, forKey: .pageCount)
        try container.encode(status, forKey: .status)
        try container.encode(currentPage, forKey: .currentPage)
        try container.encode(blurb, forKey: .blurb)
        try container.encode(moods, forKey: .moods)
        try container.encode(coverPalette, forKey: .coverPalette)
        try container.encode(coverImageURL, forKey: .coverImageURL)
        try container.encode(dateAdded, forKey: .dateAdded)
        try container.encode(dateStarted, forKey: .dateStarted)
        try container.encode(dateFinished, forKey: .dateFinished)
        try container.encode(rating, forKey: .rating)
        try container.encode(review, forKey: .review)
        try container.encode(lastSkippedAt, forKey: .lastSkippedAt)
        try container.encode(pageBeforeFinishing, forKey: .pageBeforeFinishing)
        // Only sent once the reader has arranged a shelf. A book that changes shelf loses its
        // place on the server by itself (a database trigger), so there is nothing to clear here.
        try container.encodeIfPresent(position, forKey: .position)
    }

    /// Nil when the row holds something this version of the app doesn't understand.
    var book: Book? {
        guard let status = ReadingStatus(rawValue: status) else { return nil }
        return Book(
            id: id,
            title: title,
            author: author,
            genre: genre,
            pageCount: pageCount,
            status: status,
            currentPage: currentPage,
            blurb: blurb,
            moods: moods,
            coverPalette: CoverPalette(rawValue: coverPalette) ?? .clay,
            coverImageURL: coverImageURL.flatMap { URL(string: $0) },
            dateAdded: dateAdded,
            dateStarted: dateStarted,
            dateFinished: dateFinished,
            rating: rating,
            review: review,
            lastSkippedAt: lastSkippedAt,
            pageBeforeFinishing: pageBeforeFinishing,
            position: position
        )
    }
}

nonisolated private struct ShelfRow: Codable, Sendable {
    let id: String
    let userID: UUID
    let name: String
    let position: Int

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case name, position
    }
}

nonisolated private struct ShelfBookRow: Decodable, Sendable {
    let shelfID: String
    let bookID: String
    let position: Int

    enum CodingKeys: String, CodingKey {
        case shelfID = "shelf_id"
        case bookID = "book_id"
        case position
    }
}

nonisolated private struct GoalRow: Codable, Sendable {
    let userID: UUID
    let year: Int
    let targetBooks: Int

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case year
        case targetBooks = "target_books"
    }
}

nonisolated private struct ShelfNamePatch: Encodable, Sendable {
    let name: String
}

nonisolated private struct SetShelfBooksParams: Encodable, Sendable {
    let pShelf: String
    let pBooks: [String]

    enum CodingKeys: String, CodingKey {
        case pShelf = "p_shelf"
        case pBooks = "p_books"
    }
}

nonisolated private struct SetShelfOrderParams: Encodable, Sendable {
    let pShelves: [String]

    enum CodingKeys: String, CodingKey {
        case pShelves = "p_shelves"
    }
}

nonisolated private struct ShelfPositionPatch: Encodable, Sendable {
    let position: Int
}

nonisolated private struct SetBookOrderParams: Encodable, Sendable {
    let pBooks: [String]

    enum CodingKeys: String, CodingKey {
        case pBooks = "p_books"
    }
}

extension RemoteFailure {
    /// Runs one request and turns whatever it throws into a `RemoteFailure`, so the screens never
    /// see Supabase's own error types.
    static func perform<T>(_ request: () async throws -> T) async throws -> T {
        do {
            return try await request()
        } catch let failure as RemoteFailure {
            throw failure
        } catch let error as URLError {
            throw error.code == .cancelled ? CancellationError() : RemoteFailure.offline
        } catch let error as PostgrestError {
            // 23505 is "already exists": a request, shelf or book that is already there.
            throw RemoteFailure.rejected(error.code == "23505" ? "That already exists." : error.message)
        } catch is AuthError {
            throw RemoteFailure.notSignedIn
        }
    }
}

/// The reader's collection on Supabase. Row-level security means the server only ever answers
/// for the signed-in reader's own rows when they are written, but a public account's rows are
/// readable by anyone, so every read here also names the owner.
final class SupabaseBookshelfRemote: BookshelfRemote {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: Reading

    func fetch() async throws -> Bookshelf {
        try await perform {
            let userID = try await signedInUserID()
            let owner = userID.uuidString

            async let shelves = fetchShelves(ownerID: owner)
            async let goalRows: [GoalRow] = client.from("reading_goals")
                .select().eq("user_id", value: owner).limit(1).execute().value

            let (readerShelves, goals) = try await (shelves, goalRows)

            var bookshelf = Bookshelf.empty()
            bookshelf.books = readerShelves.books
            bookshelf.collections = readerShelves.collections
            if let goal = goals.first {
                bookshelf.goal = ReadingGoal(year: goal.year, targetBooks: goal.targetBooks)
            }
            return bookshelf
        }
    }

    /// Someone's books and Collection shelves. The server only returns them if the signed-in
    /// reader is that person, one of their friends, or the account is public; otherwise the
    /// answer is empty, not an error.
    func fetchReaderShelves(ownerID: String) async throws -> ReaderShelves {
        try await perform {
            _ = try await signedInUserID()
            return try await fetchShelves(ownerID: ownerID)
        }
    }

    /// Every read names the owner: a public account's rows are readable by anyone, so asking for
    /// "all books" would otherwise return other people's as well.
    private func fetchShelves(ownerID owner: String) async throws -> ReaderShelves {
        async let bookRows: [BookRow] = client.from("books")
            .select().eq("user_id", value: owner).order("date_added").execute().value
        async let shelfRows: [ShelfRow] = client.from("collection_shelves")
            .select().eq("user_id", value: owner).order("position").order("created_at").execute().value
        async let shelfBookRows: [ShelfBookRow] = client.from("shelf_books")
            .select("shelf_id, book_id, position").eq("user_id", value: owner).order("position").execute().value

        let (books, shelves, shelfBooks) = try await (bookRows, shelfRows, shelfBookRows)

        let collections = shelves.map { shelf in
            CollectionShelf(
                id: shelf.id,
                name: shelf.name,
                bookIDs: shelfBooks.filter { $0.shelfID == shelf.id }.map(\.bookID)
            )
        }
        return ReaderShelves(books: books.compactMap(\.book), collections: collections)
    }

    // MARK: Books

    func insert(_ books: [Book], ignoringDuplicates: Bool) async throws {
        guard !books.isEmpty else { return }
        try await perform {
            let userID = try await signedInUserID()
            let rows = books.map { BookRow($0, userID: userID) }
            if ignoringDuplicates {
                try await client.from("books")
                    .upsert(rows, onConflict: "user_id,id", ignoreDuplicates: true)
                    .execute()
            } else {
                try await client.from("books").insert(rows).execute()
            }
        }
    }

    func update(_ book: Book) async throws {
        try await perform {
            let userID = try await signedInUserID()
            try await client.from("books")
                .update(BookRow(book, userID: userID))
                .eq("user_id", value: userID.uuidString)
                .eq("id", value: book.id)
                .execute()
        }
    }

    func delete(bookIDs: [Book.ID]) async throws {
        guard !bookIDs.isEmpty else { return }
        try await perform {
            let userID = try await signedInUserID()
            // The shelf rows that held these books go with them (the database cascades).
            try await client.from("books")
                .delete()
                .eq("user_id", value: userID.uuidString)
                .in("id", values: bookIDs)
                .execute()
        }
    }

    // MARK: Collection shelves

    func insert(_ shelf: CollectionShelf, position: Int) async throws {
        try await perform {
            let userID = try await signedInUserID()
            try await client.from("collection_shelves")
                .insert(ShelfRow(id: shelf.id, userID: userID, name: shelf.name, position: position))
                .execute()
        }
    }

    func rename(shelfID: CollectionShelf.ID, to name: String) async throws {
        try await perform {
            let userID = try await signedInUserID()
            try await client.from("collection_shelves")
                .update(ShelfNamePatch(name: name))
                .eq("user_id", value: userID.uuidString)
                .eq("id", value: shelfID)
                .execute()
        }
    }

    func deleteShelf(_ shelfID: CollectionShelf.ID) async throws {
        try await perform {
            let userID = try await signedInUserID()
            try await client.from("collection_shelves")
                .delete()
                .eq("user_id", value: userID.uuidString)
                .eq("id", value: shelfID)
                .execute()
        }
    }

    func setShelfOrder(_ shelfIDs: [CollectionShelf.ID]) async throws {
        try await perform {
            do {
                try await client
                    .rpc("set_shelf_order", params: SetShelfOrderParams(pShelves: shelfIDs))
                    .execute()
            } catch let error as PostgrestError where error.code == "PGRST202" {
                // The database function isn't installed (0003_set_shelf_order.sql hasn't been run).
                // Move the shelves one request at a time instead: slower, but it works.
                let userID = try await signedInUserID()
                for (index, shelfID) in shelfIDs.enumerated() {
                    try await client.from("collection_shelves")
                        .update(ShelfPositionPatch(position: index))
                        .eq("user_id", value: userID.uuidString)
                        .eq("id", value: shelfID)
                        .execute()
                }
            }
        }
    }

    func setBookOrder(_ bookIDs: [Book.ID]) async throws {
        try await perform {
            try await client
                .rpc("set_book_order", params: SetBookOrderParams(pBooks: bookIDs))
                .execute()
        }
    }

    func setShelfBooks(_ bookIDs: [Book.ID], shelfID: CollectionShelf.ID) async throws {
        try await perform {
            try await client
                .rpc("set_shelf_books", params: SetShelfBooksParams(pShelf: shelfID, pBooks: bookIDs))
                .execute()
        }
    }

    // MARK: Goal

    func setGoal(_ goal: ReadingGoal) async throws {
        try await perform {
            let userID = try await signedInUserID()
            try await client.from("reading_goals")
                .upsert(GoalRow(userID: userID, year: goal.year, targetBooks: goal.targetBooks), onConflict: "user_id")
                .execute()
        }
    }

    // MARK: Helpers

    private func signedInUserID() async throws -> UUID {
        guard client.auth.currentSession != nil else { throw RemoteFailure.notSignedIn }
        // Asking for the session (not just the cached one) renews an expired token first.
        return try await client.auth.session.user.id
    }

    @discardableResult
    private func perform<T>(_ request: () async throws -> T) async throws -> T {
        try await RemoteFailure.perform(request)
    }
}
