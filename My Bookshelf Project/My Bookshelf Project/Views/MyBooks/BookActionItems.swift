import SwiftUI

/// The actions for one book on My Books, shared by the long-press menu and the VoiceOver actions
/// so they never disagree.
///
/// On a Queue shelf a book can only be deleted from the account. On a Collection shelf it can
/// also be taken off that shelf, which leaves it in the collection and still Finished.
struct BookActionItems: View {
    let book: Book
    let kind: ShelfSection.Kind
    let viewModel: MyBooksViewModel

    var body: some View {
        ForEach(ReadingStatus.allCases.filter { $0 != book.status }) { status in
            Button("Move to \(status.label)") { _ = viewModel.move(book.id, to: status) }
        }

        if book.status == .finished {
            Button("Add to shelf…", systemImage: "books.vertical") {
                viewModel.beginAddingToShelf(book)
            }
            Button(book.review == nil ? "Rate, review & date…" : "Edit rating, review & date…", systemImage: "star.bubble") {
                viewModel.beginReview(of: book)
            }
        }

        if case .collection(let shelfID) = kind {
            Button("Remove from shelf", systemImage: "minus.circle") {
                viewModel.removeFromShelf(book, shelfID: shelfID)
            }
        }

        Button("Delete from my books", systemImage: "trash", role: .destructive) {
            viewModel.requestDeletion(of: book)
        }
    }
}
