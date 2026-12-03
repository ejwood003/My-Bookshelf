import Foundation

/// A copy of one reader's collection kept on this phone, so the shelves can still be read
/// without a connection. The server is the source of truth; this is only a cache of it.
protocol BookshelfRepository {
    func load() -> Bookshelf?
    func save(_ bookshelf: Bookshelf) throws
    /// Deletes the copy. Called when the reader signs out, so the next person can't read it.
    func erase()
}

/// Stores the whole shelf as one JSON document in Application Support.
struct JSONFileBookshelfRepository: BookshelfRepository {
    private let fileURL: URL

    /// One file per account, so two readers on the same phone never see each other's shelves.
    /// Bump the version in the name when the stored shape changes, so old data is ignored
    /// rather than crashing.
    init(accountID: String) {
        fileURL = URL.applicationSupportDirectory.appending(path: "bookshelf-v2-\(accountID).json")
    }

    func load() -> Bookshelf? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? Self.decoder.decode(Bookshelf.self, from: data)
    }

    func save(_ bookshelf: Bookshelf) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try Self.encoder.encode(bookshelf)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }

    func erase() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

/// Keeps the shelf in memory only. Used by tests.
final class InMemoryBookshelfRepository: BookshelfRepository {
    private var stored: Bookshelf?

    init(_ bookshelf: Bookshelf? = nil) {
        stored = bookshelf
    }

    func load() -> Bookshelf? { stored }

    func save(_ bookshelf: Bookshelf) throws {
        stored = bookshelf
    }

    func erase() {
        stored = nil
    }
}
