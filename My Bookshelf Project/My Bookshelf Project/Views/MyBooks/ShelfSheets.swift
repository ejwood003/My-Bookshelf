import SwiftUI

/// Name a new Collection shelf, or rename one.
struct ShelfEditorSheet: View {
    let shelf: BookshelfViewModel
    let request: ShelfEditorRequest

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var errorMessage: String?
    @FocusState private var isFocused: Bool

    private var isRenaming: Bool {
        if case .rename = request { true } else { false }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Shelf name", text: $name)
                        .focused($isFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .onChange(of: name) { errorMessage = nil }
                } footer: {
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    } else {
                        Text("Up to \(CollectionShelf.maxNameLength) characters, like \"Favorites\" or \"Book club\".")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground)
            .navigationTitle(isRenaming ? "Rename shelf" : "New shelf")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isRenaming ? "Save" : "Create", action: save)
                        .disabled(CollectionShelf.cleaned(name).isEmpty)
                }
            }
            .onAppear {
                if case .rename(let id) = request, let existing = shelf.collection(withID: id) {
                    name = existing.name
                }
                isFocused = true
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        do {
            switch request {
            case .new:
                try shelf.createCollection(named: name)
            case .rename(let id):
                try shelf.renameCollection(id, to: name)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Tick the Collection shelves a finished book belongs on, or make a new one.
struct AddToShelfSheet: View {
    let shelf: BookshelfViewModel
    let bookID: Book.ID

    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if shelf.collections.isEmpty {
                        Text("You don't have any shelves yet. Make one below.")
                            .foregroundStyle(Theme.inkFaint)
                    }
                    ForEach(shelf.collections) { collection in
                        Toggle(isOn: Binding(
                            get: { shelf.collectionIDs(containing: bookID).contains(collection.id) },
                            set: { shelf.setBook(bookID, onShelf: collection.id, to: $0) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(collection.name)
                                Text(ReadingFormat.pluralize(collection.bookIDs.count, "book"))
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkFaint)
                            }
                        }
                    }
                } header: {
                    if let book = shelf.book(withID: bookID) {
                        Text(book.title)
                    }
                }

                Section {
                    TextField("New shelf name", text: $newName)
                        .onSubmit(createAndAdd)
                        .onChange(of: newName) { errorMessage = nil }
                    Button("Create shelf and add book", systemImage: "plus", action: createAndAdd)
                        .disabled(CollectionShelf.cleaned(newName).isEmpty)
                } header: {
                    Text("New shelf")
                } footer: {
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground)
            .navigationTitle("Add to shelf")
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

    private func createAndAdd() {
        do {
            let created = try shelf.createCollection(named: newName)
            shelf.setBook(bookID, onShelf: created.id, to: true)
            newName = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Pick books from My Books to put on a Collection shelf, or add a brand-new one. A book on a shelf
/// has to be finished, so any picked book that isn't is marked finished, but only after the reader
/// agrees to that.
struct AddBooksToShelfSheet: View {
    let shelf: BookshelfViewModel
    let collection: CollectionShelf
    /// Called once the books are on the shelf: how many, and how many had to be marked finished.
    let onAdded: (_ added: Int, _ markedFinished: Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var picked: [Book.ID] = []
    @State private var searchText = ""
    @State private var isConfirming = false
    @State private var isAddingNewBook = false

    /// Books not yet on this shelf: finished ones first, then the rest.
    private var candidates: [Book] {
        _ = shelf.revision
        let onShelf = Set(shelf.collection(withID: collection.id)?.bookIDs ?? [])
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return shelf.books
            .filter { !onShelf.contains($0.id) }
            .filter {
                query.isEmpty
                    || $0.title.localizedCaseInsensitiveContains(query)
                    || $0.author.localizedCaseInsensitiveContains(query)
            }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private var finished: [Book] { candidates.filter { $0.status == .finished } }
    private var unfinished: [Book] { candidates.filter { $0.status != .finished } }

    private var pickedUnfinished: [Book] {
        picked.compactMap { shelf.book(withID: $0) }.filter { $0.status != .finished }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Add a new finished book…", systemImage: "plus.circle") {
                        isAddingNewBook = true
                    }
                } footer: {
                    Text("A book on a Collection shelf is always finished.")
                }

                if !finished.isEmpty {
                    Section("Finished") {
                        ForEach(finished) { row(for: $0) }
                    }
                }

                if !unfinished.isEmpty {
                    Section {
                        ForEach(unfinished) { row(for: $0) }
                    } header: {
                        Text("Not finished yet")
                    } footer: {
                        Text("Adding one of these marks it as finished.")
                    }
                }

                if candidates.isEmpty {
                    Section {
                        Text(searchText.isEmpty
                             ? "Every book you have is already on this shelf."
                             : "No books match your search.")
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground)
            .searchable(text: $searchText, prompt: "Search your books")
            .navigationTitle("Add to \(collection.name)")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(picked.isEmpty ? "Add" : "Add \(picked.count)", action: addTapped)
                        .fontWeight(.semibold)
                        .disabled(picked.isEmpty)
                }
            }
            .confirmationDialog(
                pickedUnfinished.count == 1
                    ? "Mark this book as finished?"
                    : "Mark \(pickedUnfinished.count) books as finished?",
                isPresented: $isConfirming,
                titleVisibility: .visible
            ) {
                Button("Mark as finished and add") { add() }
            } message: {
                Text("Only finished books can be on a Collection shelf. \(unfinishedNames) will move to your Finished shelf with every page read.")
            }
            .sheet(isPresented: $isAddingNewBook) {
                AddBookView(shelf: shelf, defaultStatus: .finished, lockedStatus: .finished) { book in
                    let result = shelf.addBooks([book.id], toShelf: collection.id)
                    onAdded(result.added, 0)
                    dismiss()
                }
            }
        }
        .presentationDetents([.large])
    }

    private var unfinishedNames: String {
        let titles = pickedUnfinished.map(\.title)
        switch titles.count {
        case 0: return ""
        case 1: return titles[0]
        case 2: return "\(titles[0]) and \(titles[1])"
        default: return "\(titles[0]), \(titles[1]) and \(titles.count - 2) more"
        }
    }

    private func row(for book: Book) -> some View {
        let isPicked = picked.contains(book.id)
        return Button {
            if isPicked {
                picked.removeAll { $0 == book.id }
            } else {
                picked.append(book.id)
            }
        } label: {
            HStack(spacing: 12) {
                BookCoverView(book: book, width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(book.title)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Text(book.author)
                        .font(.caption)
                        .foregroundStyle(Theme.inkSoft)
                    if book.status != .finished {
                        HStack(spacing: 5) {
                            StatusDot(status: book.status, size: 7)
                            Text("\(book.status.label), will be marked finished")
                        }
                        .font(.caption)
                        .foregroundStyle(Theme.inkFaint)
                    }
                }
                Spacer()
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isPicked ? Theme.accent : Theme.inkFaint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func addTapped() {
        if pickedUnfinished.isEmpty {
            add()
        } else {
            isConfirming = true
        }
    }

    private func add() {
        let result = shelf.addBooks(picked, toShelf: collection.id)
        onAdded(result.added, result.markedFinished)
        dismiss()
    }
}

/// The rating and the written review for a finished book. One review per book, up to 1,000
/// characters. Leaving it empty and saving removes the review.
struct ReviewEditorSheet: View {
    let shelf: BookshelfViewModel
    let bookID: Book.ID

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var dateFinished = Date.now
    @State private var errorMessage: String?

    private var remaining: Int { Book.maxReviewLength - text.count }

    var body: some View {
        NavigationStack {
            Form {
                if let book = shelf.book(withID: bookID) {
                    Section {
                        HStack(spacing: 12) {
                            BookCoverView(book: book, width: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(book.title).font(.headline)
                                Text(book.author)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.inkSoft)
                            }
                        }
                    }

                    Section("Your rating") {
                        StarRatingView(rating: book.rating ?? 0, size: 28) { stars in
                            shelf.rate(bookID, stars: stars)
                        }
                    }

                    Section {
                        DatePicker("Date finished", selection: $dateFinished, in: ...Date.now, displayedComponents: .date)
                    } footer: {
                        Text("Finished books are ordered by this date until you arrange the shelf yourself. It also decides which year's goal the book counts toward.")
                    }
                }

                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 160)
                        .onChange(of: text) { errorMessage = nil }
                } header: {
                    Text("Your review")
                } footer: {
                    HStack {
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.red)
                        }
                        Spacer()
                        Text("\(remaining)")
                            .monospacedDigit()
                            .foregroundStyle(remaining < 0 ? .red : Theme.inkFaint)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground)
            .navigationTitle("Rating, review & date")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(remaining < 0)
                }
            }
            .onAppear {
                let book = shelf.book(withID: bookID)
                text = book?.review ?? ""
                dateFinished = book?.dateFinished ?? .now
            }
        }
    }

    private func save() {
        do {
            try shelf.setReview(text, for: bookID)
            shelf.setDateFinished(dateFinished, for: bookID)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
