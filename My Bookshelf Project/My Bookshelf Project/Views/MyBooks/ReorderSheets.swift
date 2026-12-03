import SwiftUI

/// Put the books on one shelf (a Queue shelf or a Collection shelf) in a new order: press the handle on the right of a row
/// and drag it up or down. The order is saved as soon as a book is dropped.
struct ReorderBooksSheet: View {
    let viewModel: MyBooksViewModel
    let kind: ShelfSection.Kind

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let arranged = viewModel.arrangedShelf {
                    List {
                        Section {
                            ForEach(arranged.books) { book in
                                HStack(spacing: 12) {
                                    BookCoverView(book: book, width: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(book.title)
                                            .font(.headline)
                                            .foregroundStyle(Theme.ink)
                                            .lineLimit(2)
                                        Text(book.author)
                                            .font(.subheadline)
                                            .foregroundStyle(Theme.inkSoft)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.vertical, 2)
                                .accessibilityElement(children: .combine)
                            }
                            .onMove { source, destination in
                                withAnimation { viewModel.moveBooks(on: kind, fromOffsets: source, toOffset: destination) }
                            }
                        } footer: {
                            Text(arranged.books.count < 2
                                 ? "Add more books to this shelf to put them in an order."
                                 : "Press and hold the handle on the right of a book, then drag it up or down.")
                        }
                    }
                    .scrollContentBackground(.hidden)
                    #if os(iOS)
                    .environment(\.editMode, .constant(.active))
                    #endif
                } else {
                    ContentUnavailableView("This shelf is gone", systemImage: "books.vertical")
                }
            }
            .background(Theme.pageBackground)
            .navigationTitle(viewModel.arrangedShelf?.title ?? "Reorder books")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// Put the Collection shelves in a new order: drag a shelf up or down by its handle.
struct ReorderShelvesSheet: View {
    let viewModel: MyBooksViewModel
    let shelf: BookshelfViewModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(shelf.collections) { collection in
                        HStack(spacing: 10) {
                            Image(systemName: "bookmark.fill")
                                .foregroundStyle(Theme.gold)
                            Text(collection.name)
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text(ReadingFormat.pluralize(collection.bookIDs.count, "book"))
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkFaint)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .onMove { source, destination in
                        withAnimation { viewModel.moveShelves(fromOffsets: source, toOffset: destination) }
                    }
                } footer: {
                    Text(shelf.collections.count < 2
                         ? "Make another shelf to put them in an order."
                         : "Press and hold the handle on the right of a shelf, then drag it up or down.")
                }
            }
            .scrollContentBackground(.hidden)
            #if os(iOS)
            .environment(\.editMode, .constant(.active))
            #endif
            .background(Theme.pageBackground)
            .navigationTitle("Reorder shelves")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// "Sort by" for one shelf, as a submenu of its "..." button. Each shelf offers the sorts that
/// make sense for it (see `ShelfSortOrder.options(for:)`).
struct ShelfSortMenu: View {
    let viewModel: MyBooksViewModel
    let kind: ShelfSection.Kind

    var body: some View {
        Menu("Sort by", systemImage: "line.3.horizontal.decrease") {
            Picker("Sort by", selection: Binding(
                get: { viewModel.sortOrder(for: kind) },
                set: { order in
                    withAnimation(.spring(duration: 0.45)) { viewModel.setSortOrder(order, for: kind) }
                }
            )) {
                ForEach(ShelfSortOrder.options(for: kind)) { order in
                    Text(order.label).tag(order)
                }
            }
            .pickerStyle(.inline)
        }
    }
}

/// What the "..." button on a Collection shelf offers, on the bookcase and in the checklist.
struct ShelfMenuItems: View {
    let viewModel: MyBooksViewModel
    let shelfID: CollectionShelf.ID

    var body: some View {
        Button("Add books…", systemImage: "plus") { viewModel.beginAddingBooks(to: shelfID) }
        ShelfSortMenu(viewModel: viewModel, kind: .collection(shelfID))
        Button("Rename shelf…", systemImage: "pencil") { viewModel.beginEditing(shelfID) }
        Button("Reorder books…", systemImage: "arrow.up.arrow.down") { viewModel.beginArranging(.collection(shelfID)) }
        Button("Move shelf up", systemImage: "chevron.up") {
            withAnimation(.spring(duration: 0.35)) { viewModel.moveShelf(shelfID, by: -1) }
        }
        .disabled(!viewModel.canMoveShelf(shelfID, by: -1))
        Button("Move shelf down", systemImage: "chevron.down") {
            withAnimation(.spring(duration: 0.35)) { viewModel.moveShelf(shelfID, by: 1) }
        }
        .disabled(!viewModel.canMoveShelf(shelfID, by: 1))
        Button("Delete shelf", systemImage: "trash", role: .destructive) {
            viewModel.requestShelfDeletion(shelfID)
        }
    }
}
