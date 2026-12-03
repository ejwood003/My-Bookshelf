import Foundation

/// A search result from Open Library, already shaped for the add-book form.
struct OpenLibraryBook: Identifiable, Hashable {
    /// The work key, e.g. "/works/OL45804W".
    let id: String
    let title: String
    let author: String
    let pageCount: Int?
    let firstPublished: Int?
    let coverURL: URL?
    let thumbnailURL: URL?
    let subjects: [String]

    /// Maps Open Library's long subject list onto the short genre names the shelf uses.
    var suggestedGenre: String {
        let lowered = subjects.map { $0.lowercased() }
        for (keyword, genre) in Self.genreKeywords where lowered.contains(where: { $0.contains(keyword) }) {
            return genre
        }
        return ""
    }

    /// Mood words the recommendation engine can use, inferred from the subjects.
    var suggestedMoods: [String] {
        let lowered = subjects.map { $0.lowercased() }
        var moods: [String] = []
        for (keyword, mood) in Self.moodKeywords where !moods.contains(mood) {
            if lowered.contains(where: { $0.contains(keyword) }) {
                moods.append(mood)
            }
            if moods.count == 2 { break }
        }
        return moods
    }

    private static let genreKeywords: [(String, String)] = [
        ("science fiction", "Science Fiction"),
        ("fantasy", "Fantasy"),
        ("mystery", "Mystery"),
        ("detective", "Mystery"),
        ("thriller", "Thriller"),
        ("horror", "Horror"),
        ("romance", "Romance"),
        ("historical fiction", "Historical Fiction"),
        ("mythology", "Mythology"),
        ("biography", "Memoir"),
        ("memoir", "Memoir"),
        ("poetry", "Poetry"),
        ("young adult", "Young Adult"),
        ("juvenile", "Young Adult"),
        ("nature", "Nature Writing"),
        ("history", "Nonfiction"),
        ("science", "Nonfiction"),
        ("fiction", "Literary Fiction"),
    ]

    private static let moodKeywords: [(String, String)] = [
        ("humor", "funny"),
        ("comed", "funny"),
        ("adventure", "adventurous"),
        ("magic", "immersive"),
        ("mystery", "twisty"),
        ("suspense", "twisty"),
        ("love", "tender"),
        ("family", "tender"),
        ("friendship", "cozy"),
        ("war", "sweeping"),
        ("philosophy", "thought-provoking"),
        ("science", "brainy"),
        ("death", "unsettling"),
        ("hope", "hopeful"),
    ]
}

/// Searches the free Open Library catalogue so a reader can add a book without typing
/// every detail, and so the shelf can show real covers.
struct OpenLibraryService {
    var session: URLSession = .shared

    func search(_ query: String) async throws -> [OpenLibraryBook] {
        var components = URLComponents(string: "https://openlibrary.org/search.json")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "12"),
            URLQueryItem(name: "fields", value: "key,title,author_name,number_of_pages_median,cover_i,first_publish_year,subject"),
        ]
        guard let url = components.url else { return [] }

        let response: SearchResponse = try await fetch(url)
        return response.docs.map { doc in
            OpenLibraryBook(
                id: doc.key,
                title: doc.title,
                author: doc.authorNames?.first ?? "",
                pageCount: doc.pageCount,
                firstPublished: doc.firstPublished,
                coverURL: doc.coverID.flatMap { URL(string: "https://covers.openlibrary.org/b/id/\($0)-L.jpg") },
                thumbnailURL: doc.coverID.flatMap { URL(string: "https://covers.openlibrary.org/b/id/\($0)-M.jpg") },
                subjects: Array((doc.subjects ?? []).prefix(30))
            )
        }
    }

    /// The first couple of sentences of the work's description, if Open Library has one.
    func summary(for book: OpenLibraryBook) async -> String? {
        guard let url = URL(string: "https://openlibrary.org\(book.id).json"),
              let work: WorkResponse = try? await fetch(url),
              let description = work.description else { return nil }

        let cleaned = description
            .components(separatedBy: "\n").first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let sentences = cleaned.split(separator: ". ", omittingEmptySubsequences: true).prefix(2)
        let summary = sentences.joined(separator: ". ")
        guard !summary.isEmpty else { return nil }
        return summary.hasSuffix(".") ? summary : summary + "."
    }

    private func fetch<Response: Decodable>(_ url: URL) async throws -> Response {
        var request = URLRequest(url: url)
        request.setValue("MyBookshelf-iOS/1.0 (IS 543 student project)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }
}

// MARK: - Response shapes

private struct SearchResponse: Decodable {
    let docs: [Doc]

    struct Doc: Decodable {
        let key: String
        let title: String
        let authorNames: [String]?
        let pageCount: Int?
        let coverID: Int?
        let firstPublished: Int?
        let subjects: [String]?

        enum CodingKeys: String, CodingKey {
            case key, title
            case authorNames = "author_name"
            case pageCount = "number_of_pages_median"
            case coverID = "cover_i"
            case firstPublished = "first_publish_year"
            case subjects = "subject"
        }
    }
}

/// A work's description arrives either as a plain string or as `{ "value": "…" }`.
private struct WorkResponse: Decodable {
    let description: String?

    private enum CodingKeys: String, CodingKey {
        case description
    }

    private struct TextValue: Decodable {
        let value: String
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let text = try? container.decode(String.self, forKey: .description) {
            description = text
        } else {
            description = try? container.decode(TextValue.self, forKey: .description).value
        }
    }
}
