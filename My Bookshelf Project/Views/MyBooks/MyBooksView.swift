import SwiftUI

/// Screen 1 — what do I have? The shelves come first and the covers do the talking. The one
/// prominent action is the way out of the "I own too many books to choose" problem.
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
            Group {
                switch viewModel.layout {
                case .shelves: shelvesLayout
                case .checklist: checklistLayout
                }
            }
            .background(Theme.pageBackground.ignoresSafeArea())
            .navigationTitle("My Bookshelf")
            .toolbar { toolbarContent }
            .sheet(item: $viewModel.addingTo) { status in
                AddBookView(shelf: shelf, defaultStatus: status)
            }
            .navigationDestination(item: $viewModel.deck) { request in
                BookDeckView(shelf: shelf, request: request) {
                    viewModel.deck = nil
                    router.selectedTab = .progress
                }
            }
            .confirmationDialog(
                "Restore the sample shelf?",
                isPresented: $viewModel.isConfirmingReset,
                titleVisibility: .visible
            ) {
                Button("Restore sample shelf", role: .destructive) { viewModel.resetShelf() }
            } message: {
                Text("Every book you added and every page you recorded will be replaced with the starting collection.")
            }
        }
    }

    // MARK: Shelves layout

    private var shelvesLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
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

                BookcaseView(
                    sections: viewModel.sections,
                    onSelect: { book, section in viewModel.openDeck(at: book, in: section) },
                    onAdd: { viewModel.addingTo = $0 },
                    onMove: { id, status in
                        withAnimation(.spring(duration: 0.45)) { viewModel.move(id, to: status) }
                    }
                )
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
            Section {
                collectionProgress
            } footer: {
                Text("Tick a book to mark it finished. Untick it to put it back where it was. Swipe for more.")
            }

            ForEach(viewModel.sections) { section in
                Section {
                    if section.books.isEmpty {
                        Text(section.status.emptyMessage)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkFaint)
                    }
                    ForEach(section.books) { book in
                        ChecklistRow(
                            book: book,
                            onToggle: { viewModel.toggleFinished(book) },
                            onOpen: { viewModel.openDeck(at: book, in: section) }
                        )
                        .swipeActions(edge: .leading) {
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
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                viewModel.remove(book)
                            } label: {
                                Label("Remove", systemImage: "trash")
                            }
                            if book.status != .wantToRead {
                                Button {
                                    viewModel.moveToWantToRead(book)
                                } label: {
                                    Label("Want to Read", systemImage: "bookmark")
                                }
                                .tint(ReadingStatus.wantToRead.tone)
                            }
                        }
                    }
                } header: {
                    HStack(spacing: 8) {
                        StatusDot(status: section.status)
                        Text(section.status.label)
                        Text("\(section.books.count)")
                            .foregroundStyle(Theme.inkFaint)
                        Spacer()
                        Button {
                            viewModel.addingTo = section.status
                        } label: {
                            Label("Add", systemImage: "plus")
                                .labelStyle(.iconOnly)
                        }
                        .accessibilityLabel("Add a book to \(section.status.label)")
                    }
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .textCase(nil)
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                withAnimation(.spring(duration: 0.45)) { viewModel.shuffle() }
            } label: {
                Label("Shuffle", systemImage: "shuffle")
            }

            Menu {
                Picker("Layout", selection: $viewModel.layout) {
                    ForEach(ShelfLayout.allCases) { layout in
                        Label(layout.label, systemImage: layout.systemImage).tag(layout)
                    }
                }
                Picker("Sort by", selection: Binding(
                    get: { viewModel.sortOrder },
                    set: { order in withAnimation(.spring(duration: 0.45)) { viewModel.setSortOrder(order) } }
                )) {
                    ForEach(ShelfSortOrder.allCases) { order in
                        Text(order.label).tag(order)
                    }
                }
                Toggle("Sound effects", systemImage: "speaker.wave.2", isOn: $soundEnabled)
                Divider()
                Button("Restore sample shelf…", systemImage: "arrow.counterclockwise") {
                    viewModel.isConfirmingReset = true
                }
            } label: {
                Label("View options", systemImage: "line.3.horizontal.decrease.circle")
            }

            Button {
                viewModel.addingTo = .wantToRead
            } label: {
                Label("Add a book", systemImage: "plus")
            }
        }
    }
}

#Preview {
    MyBooksView(shelf: .preview(), router: AppRouter())
}
