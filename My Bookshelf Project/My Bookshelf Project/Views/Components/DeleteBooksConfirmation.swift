import SwiftUI

extension View {
    /// Asks before deleting books from the account, since their shelves, rating and review go
    /// with them. One confirmation covers any number of books and names how many.
    /// The dialog shows while `books` is not empty, and clears it when dismissed.
    func deleteBooksConfirmation(_ books: Binding<[Book]>, onDelete: @escaping ([Book]) -> Void) -> some View {
        let pending = books.wrappedValue
        let title = pending.count == 1
            ? "Delete \(pending[0].title)?"
            : "Delete \(pending.count) books?"

        return confirmationDialog(
            title,
            isPresented: Binding(
                get: { !books.wrappedValue.isEmpty },
                set: { if !$0 { books.wrappedValue = [] } }
            ),
            titleVisibility: .visible
        ) {
            Button(pending.count == 1 ? "Delete from my books" : "Delete \(pending.count) books", role: .destructive) {
                onDelete(pending)
                books.wrappedValue = []
            }
        } message: {
            Text("This also deletes their shelf tags, ratings and reviews. This can't be undone.")
        }
    }
}
