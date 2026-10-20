import Foundation

/// Where the collection is kept between launches.
protocol BookshelfRepository {
    func load() -> Bookshelf?
    func save(_ bookshelf: Bookshelf) throws
}

/// Stores the whole shelf as one JSON document in Application Support.
struct JSONFileBookshelfRepository: BookshelfRepository {
    /// Bump the version when the stored shape changes, so old data is ignored rather than crashing.
    private let fileURL: URL

    init(fileName: String = "bookshelf-v1.json") {
        fileURL = URL.applicationSupportDirectory.appending(path: fileName)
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
        try data.write(to: fileURL, options: .atomic)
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

/// Keeps the shelf in memory only. Used by SwiftUI previews.
final class InMemoryBookshelfRepository: BookshelfRepository {
    private var stored: Bookshelf?

    init(_ bookshelf: Bookshelf? = nil) {
        stored = bookshelf
    }

    func load() -> Bookshelf? { stored }

    func save(_ bookshelf: Bookshelf) throws {
        stored = bookshelf
    }
}
