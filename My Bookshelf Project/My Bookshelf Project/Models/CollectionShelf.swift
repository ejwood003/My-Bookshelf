import Foundation

/// One of the reader's own shelves in the Collection view. A shelf is a tag, not a container:
/// the same finished book can sit on several shelves, and changing a book's reading status never
/// moves it off one.
struct CollectionShelf: Identifiable, Codable, Hashable {
    static let maxShelves = 20
    static let maxNameLength = 40

    let id: String
    var name: String
    /// The books on the shelf, in the order the reader arranged them.
    var bookIDs: [Book.ID]

    static func makeID() -> String {
        UUID().uuidString.lowercased()
    }

    static func cleaned(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Why a shelf name or a new shelf was refused, in words the reader sees.
enum CollectionError: LocalizedError {
    case emptyName
    case nameTooLong
    case duplicateName
    case tooManyShelves

    var errorDescription: String? {
        switch self {
        case .emptyName: "Give the shelf a name."
        case .nameTooLong: "Shelf names can be up to \(CollectionShelf.maxNameLength) characters."
        case .duplicateName: "You already have a shelf with that name."
        case .tooManyShelves: "You can have up to \(CollectionShelf.maxShelves) shelves."
        }
    }
}

/// Why a review was refused.
enum ReviewError: LocalizedError {
    case notFinished
    case tooLong

    var errorDescription: String? {
        switch self {
        case .notFinished: "You can only review a book once you've finished it."
        case .tooLong: "Reviews can be up to \(Book.maxReviewLength) characters."
        }
    }
}
