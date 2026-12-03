import SwiftUI

/// Screen 1 — what do I have? The shelves come first and the covers do the talking. A switch at
/// the top flips between the Queue (what I'm working through) and the Collection (the shelves I
/// make for what I've read).
struct MyBooksView: View {
    @State private var viewModel: MyBooksViewModel
    @AppStorage("soundEffectsEnabled") private var soundEnabled = true
    private let shelf: BookshelfViewModel
    private let router: AppRouter

    init(shelf: BookshelfViewModel, router: AppRouter) {
        self.shelf = shelf
        self.router = router
        _viewModel = State(initialValue: MyBooksViewModel(shelf: shelf))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                modePicker

                Group {
                    switch viewModel.layout {
                    case .shelves: shelvesLayout
                    case .checklist: checklistLayout
                    }
                }
            }
            .background(Theme.pageBackground.ignoresSafeArea())
            .toast($viewModel.toast)
            .navigationTitle("My Bookshelf")
            .toolbar { toolbarContent }
            .safeAreaInset(edge: .bottom) {
                if viewModel.isSelecting { selectionBar }
            }
            .sheet(item: $viewModel.addingTo) { status in
                AddBookView(shelf: shelf, defaultStatus: status)
            }
            .sheet(item: $viewModel.shelfEditor) { request in
                ShelfEditorSheet(shelf: shelf, request: request)
            }
            .sheet(item: $viewModel.shelfReceivingBooks) { collection in
                AddBooksToShelfSheet(shelf: shelf, collection: collection) { added, marked in
                    viewModel.didAddBooks(added: added, markedFinished: marked, to: collection.name)
                }
            }
            .sheet(item: $viewModel.bookAddingToShelf) { book in
                AddToShelfSheet(shelf: shelf, bookID: book.id)
            }
            .sheet(item: $viewModel.bookBeingReviewed) { book in
                ReviewEditorSheet(shelf: shelf, bookID: book.id)
            }
            .sheet(isPresented: Binding(
                get: { viewModel.arranging != nil },
                set: { if !$0 { viewModel.arranging = nil } }
            )) {
                if let kind = viewModel.arranging {
                    ReorderBooksSheet(viewModel: viewModel, kind: kind)
                }
            }
            .sheet(isPresented: $viewModel.isArrangingShelves) {
                ReorderShelvesSheet(viewModel: viewModel, shelf: shelf)
            }
            .navigationDestination(item: $viewModel.deck) { request in
                BookDeckView(shelf: shelf, request: request) {
                    viewModel.deck = nil
                    router.selectedTab = .progress
                }
            }
            .deleteBooksConfirmation($viewModel.booksPendingDeletion) { books in
                withAnimation(.spring(duration: 0.45)) { viewModel.delete(books) }
            }
            .confirmationDialog(
                "Delete this shelf?",
                isPresented: Binding(
                    get: { viewModel.shelfPendingDeletion != nil },
                    set: { if !$0 { viewModel.shelfPendingDeletion = nil } }
                ),
                titleVisibility: .visible,
                presenting: viewModel.shelfPendingDeletion
            ) { collection in
                Button("Delete \(collection.name)", role: .destructive) {
                    withAnimation(.spring(duration: 0.45)) { viewModel.deleteShelf(collection) }
                }
            } message: { _ in
                Text("Only the shelf is deleted. Its books stay in your collection.")
            }
        }
    }

    // MARK: Queue / Collection switch

    private var modePicker: some View {
        Picker("Shelves", selection: $viewModel.mode) {
            ForEach(ShelfMode.allCases) { mode in
                Text(mode.label).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
    }

    // MARK: Shelves layout

    private var shelvesLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if viewModel.mode == .queue {
                    // Side by side on iPad and in landscape; stacked on a phone held upright.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) {
                            topCards
                        }
                        VStack(spacing: 12) {
                            topCards
                        }
                    }

                    CollectionStatsView(
                        summary: viewModel.summary,
                        goal: viewModel.goal,
                        progressText: viewModel.collectionProgressText
                    )
                } else {
                    collectionIntro
                }

                if viewModel.mode == .collection && viewModel.sections.isEmpty {
                    noShelvesYet
                } else {
                    BookcaseView(sections: viewModel.sections, viewModel: viewModel)
                }

                if viewModel.mode == .collection && !viewModel.sections.isEmpty {
                    newShelfButton
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .screenLayout()
        }
    }

    @ViewBuilder
    private var topCards: some View {
        if let book = viewModel.upNext {
            UpNextCard(book: book) { router.selectedTab = .progress }
                .frame(minWidth: 300)
        }
        ChooseNextCard { router.selectedTab = .choose }
            .frame(minWidth: 300)
    }

    private var collectionIntro: some View {
        Text("Shelves for the books you've finished. Tap + on a shelf to add books to it; a book that isn't finished yet is marked finished when you add it. Drag a book to put it in a new order, or use a shelf's ⋯ menu to reorder its books or move the shelf up or down. A book can sit on more than one shelf, and stays on it even if you read it again.")
            .font(.subheadline)
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var noShelvesYet: some View {
        VStack(spacing: 14) {
            Image(systemName: "books.vertical")
                .font(.largeTitle)
                .foregroundStyle(Theme.inkFaint)
            Text("No Collection shelves yet")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Make a shelf, like \"Favorites\" or \"Book club\", then add books you've finished.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
            Button { viewModel.beginNewShelf() } label: {
                Label("Create your first shelf", systemImage: "plus")
            }
            .buttonStyle(.glassProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .card()
    }

    private var newShelfButton: some View {
        Button { viewModel.beginNewShelf() } label: {
            Label("New shelf", systemImage: "plus")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
    }

    private var collectionProgress: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Collection read")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(viewModel.collectionProgressText)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
            }
            ProgressBar(value: viewModel.summary.finishedFraction, tint: ReadingStatus.finished.tone)
        }
        .padding(.vertical, 6)
    }

    // MARK: Checklist layout

    private var checklistLayout: some View {
        List {
            if viewModel.mode == .queue {
                Section {
                    collectionProgress
                } footer: {
                    Text("Tick a book to mark it finished. Untick it to put it back where it was. Swipe for more.")
                }
            }

            if viewModel.mode == .collection && viewModel.sections.isEmpty {
                Section {
                    noShelvesYet
                        .listRowBackground(Color.clear)
                }
            }

            ForEach(viewModel.sections) { section in
                Section {
                    if section.books.isEmpty {
                        Text(section.emptyMessage)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkFaint)
                    }
                    ForEach(section.books) { book in
                        checklistRow(book, in: section)
                    }
                } header: {
                    checklistHeader(for: section)
                }
            }

            if viewModel.mode == .collection && !viewModel.sections.isEmpty {
                Section {
                    Button { viewModel.beginNewShelf() } label: {
                        Label("New shelf", systemImage: "plus")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func checklistRow(_ book: Book, in section: ShelfSection) -> some View {
        ChecklistRow(
            book: book,
            onToggle: { viewModel.toggleFinished(book) },
            onOpen: {
                if viewModel.isSelecting {
                    viewModel.toggleSelection(of: book, in: section.kind)
                } else {
                    viewModel.openDeck(at: book, in: section)
                }
            },
            selection: viewModel.isSelecting ? viewModel.isSelected(book, in: section.kind) : nil
        )
        .swipeActions(edge: .leading) {
            if section.collectionID == nil {
                Button {
                    viewModel.toggleFinished(book)
                } label: {
                    if book.status == .finished {
                        Label("Not finished", systemImage: "arrow.uturn.backward")
                    } else {
                        Label("Finished", systemImage: "checkmark")
                    }
                }
                .tint(book.status == .finished ? Theme.inkSoft : Theme.gold)
            }
            if book.status == .finished {
                Button {
                    viewModel.beginAddingToShelf(book)
                } label: {
                    Label("Add to shelf", systemImage: "books.vertical")
                }
                .tint(Theme.accent)
            }
        }
        .swipeActions(edge: .trailing) {
            // No destructive role: that would slide the row away before the reader confirms.
            Button {
                viewModel.requestDeletion(of: book)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)
            if let shelfID = section.collectionID {
                Button {
                    viewModel.removeFromShelf(book, shelfID: shelfID)
                } label: {
                    Label("Remove from shelf", systemImage: "minus.circle")
                }
                .tint(Theme.inkSoft)
            } else if book.status != .wantToRead {
                Button {
                    viewModel.moveToWantToRead(book)
                } label: {
                    Label("Want to Read", systemImage: "bookmark")
                }
                .tint(ReadingStatus.wantToRead.tone)
            }
        }
        .contextMenu {
            BookActionItems(book: book, kind: section.kind, viewModel: viewModel)
        }
        // Drag a row onto another to put it in a new order.
        .draggable(book.id)
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first else { return false }
            if let shelfID = section.collectionID {
                withAnimation { viewModel.reorder(id, before: book.id, in: shelfID) }
                return true
            }
            if let status = section.status {
                return withAnimation { viewModel.reorder(id, before: book.id, inQueue: status) }
            }
            return false
        }
    }

    private func checklistHeader(for section: ShelfSection) -> some View {
        HStack(spacing: 8) {
            if let status = section.status {
                StatusDot(status: status)
            } else {
                Image(systemName: "bookmark.fill")
                    .foregroundStyle(Theme.gold)
            }
            Text(section.title)
            Text("\(section.books.count)")
                .foregroundStyle(Theme.inkFaint)
            if viewModel.sortOrder(for: section.kind) != .relevance {
                Text("by \(viewModel.sortOrder(for: section.kind).label)")
                    .font(.caption)
                    .foregroundStyle(Theme.inkFaint)
            }
            Spacer()
            if let status = section.status {
                Menu {
                    ShelfSortMenu(viewModel: viewModel, kind: section.kind)
                    Button("Reorder books…", systemImage: "arrow.up.arrow.down") {
                        viewModel.beginArranging(section.kind)
                    }
                    .disabled(section.books.count < 2)
                } label: {
                    Label("Shelf options", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                }
                Button {
                    viewModel.addingTo = status
                } label: {
                    Label("Add", systemImage: "plus")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel("Add a book to \(section.title)")
            } else if let shelfID = section.collectionID {
                Menu {
                    ShelfMenuItems(viewModel: viewModel, shelfID: shelfID)
                } label: {
                    Label("Shelf options", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                }
                Button {
                    viewModel.beginAddingBooks(to: shelfID)
                } label: {
                    Label("Add", systemImage: "plus")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel("Add books to \(section.title)")
            }
        }
        .font(.headline)
        .foregroundStyle(Theme.ink)
        .textCase(nil)
    }

    // MARK: Select mode

    private var selectionBar: some View {
        VStack(spacing: 10) {
            Text(viewModel.selectedCount == 0
                 ? "Tick books to act on them"
                 : "\(viewModel.selectedCount) selected")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.inkSoft)

            HStack(spacing: 12) {
                if viewModel.selectionIncludesShelfBooks {
                    Button {
                        withAnimation(.spring(duration: 0.45)) { viewModel.removeSelectionFromShelves() }
                    } label: {
                        Label("Remove from shelf", systemImage: "minus.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }

                Button(role: .destructive) {
                    viewModel.requestDeletionOfSelection()
                } label: {
                    Label("Delete from my books", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .tint(.red)
            }
            .controlSize(.large)
            .disabled(viewModel.selectedCount == 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if viewModel.isSelecting {
            ToolbarItem(placement: .cancellationAction) {
                Button("Select all") { viewModel.selectAll() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { viewModel.stopSelecting() }
            }
        } else {
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Button("Select", systemImage: "checkmark.circle") { viewModel.startSelecting() }
                    if viewModel.mode == .collection && shelf.collections.count > 1 {
                        Button("Reorder shelves…", systemImage: "arrow.up.arrow.down") {
                            viewModel.isArrangingShelves = true
                        }
                    }
                    Picker("Layout", selection: $viewModel.layout) {
                        ForEach(ShelfLayout.allCases) { layout in
                            Label(layout.label, systemImage: layout.systemImage).tag(layout)
                        }
                    }
                    Picker("Sort all shelves by", selection: Binding<ShelfSortOrder?>(
                        get: { viewModel.commonSortOrder },
                        set: { order in
                            guard let order else { return }
                            withAnimation(.spring(duration: 0.45)) { viewModel.setSortOrderForAll(order) }
                        }
                    )) {
                        ForEach(ShelfSortOrder.general) { order in
                            Text(order.label).tag(Optional(order))
                        }
                    }
                    Toggle("Sound effects", systemImage: "speaker.wave.2", isOn: $soundEnabled)
                } label: {
                    Label("View options", systemImage: "line.3.horizontal.decrease.circle")
                }

                if viewModel.mode == .queue {
                    Button {
                        viewModel.addingTo = .wantToRead
                    } label: {
                        Label("Add a book", systemImage: "plus")
                    }
                } else {
                    Button {
                        viewModel.beginNewShelf()
                    } label: {
                        Label("New shelf", systemImage: "plus")
                    }
                }
            }
        }
    }
}

#Preview {
    MyBooksView(shelf: .preview(), router: AppRouter())
}
