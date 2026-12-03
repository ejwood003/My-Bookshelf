import SwiftUI

/// Adding a book: search Open Library to fill everything in, or just type a title and author.
struct AddBookView: View {
    @State private var viewModel: AddBookViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?
    /// Set when the book can only be added to one shelf (a Collection shelf needs a finished book).
    private let lockedStatus: ReadingStatus?

    private enum Field {
        case search, title, author, pages
    }

    init(
        shelf: BookshelfViewModel,
        defaultStatus: ReadingStatus,
        lockedStatus: ReadingStatus? = nil,
        onAdded: ((Book) -> Void)? = nil
    ) {
        self.lockedStatus = lockedStatus
        _viewModel = State(initialValue: AddBookViewModel(
            shelf: shelf, defaultStatus: lockedStatus ?? defaultStatus, onAdded: onAdded
        ))
    }

    var body: some View {
        NavigationStack {
            Form {
                searchSection
                detailsSection
                shelfSection
                finishedDateSection
                optionalSection

                if let error = viewModel.errorMessage {
                    Section {
                        Label(error, systemImage: "exclamationmark.circle")
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(lockedStatus == nil ? "Add a book" : "Add a finished book")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { save() }
                        .fontWeight(.semibold)
                }
            }
            .task(id: viewModel.searchQuery) {
                // Waits for a pause in typing before searching, and cancels if the reader keeps going.
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                await viewModel.search()
            }
            .onAppear { focusedField = .search }
        }
        .tint(Theme.accent)
    }

    // MARK: Sections

    private var searchSection: some View {
        Section {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.inkFaint)
                TextField("Search by title or author", text: $viewModel.searchQuery)
                    .focused($focusedField, equals: .search)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { Task { await viewModel.search() } }
                if viewModel.isSearching {
                    ProgressView()
                }
            }

            if let message = viewModel.searchMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }

            ForEach(viewModel.searchResults) { result in
                Button {
                    focusedField = nil
                    Task { await viewModel.select(result) }
                } label: {
                    SearchResultRow(result: result, isSelected: viewModel.selectedResultID == result.id)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Find it on Open Library")
        } footer: {
            Text("Pick a match to fill in the details and use its real cover. Nothing here? Just type the details below.")
        }
    }

    private var detailsSection: some View {
        Section("The basics") {
            HStack(alignment: .top, spacing: 16) {
                BookCoverView(book: viewModel.previewBook, width: 64)
                    .animation(.default, value: viewModel.previewBook.coverPalette)
                VStack(spacing: 10) {
                    TextField("Title", text: $viewModel.title, prompt: Text("Middlemarch"))
                        .focused($focusedField, equals: .title)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .author }
                    Divider()
                    TextField("Author", text: $viewModel.author, prompt: Text("George Eliot"))
                        .focused($focusedField, equals: .author)
                        .submitLabel(.done)
                }
                .font(.body)
            }
            .padding(.vertical, 4)

            if viewModel.coverImageURL != nil {
                Button("Use a drawn cover instead", systemImage: "paintbrush") {
                    viewModel.clearSelection()
                }
                .font(.footnote)
            }
        }
    }

    @ViewBuilder
    private var shelfSection: some View {
        if let lockedStatus {
            Section {
                HStack(spacing: 12) {
                    StatusDot(status: lockedStatus, size: 10)
                    Text(lockedStatus.label)
                        .foregroundStyle(Theme.ink)
                }
            } header: {
                Text("Which shelf?")
            } footer: {
                Text("A book on a Collection shelf is always finished, so this one goes on your Finished shelf too.")
            }
        } else {
            choosableShelfSection
        }
    }

    private var choosableShelfSection: some View {
        Section("Which shelf?") {
            ForEach(ReadingStatus.allCases) { status in
                Button {
                    viewModel.status = status
                } label: {
                    HStack(spacing: 12) {
                        StatusDot(status: status, size: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(status.label)
                                .foregroundStyle(Theme.ink)
                            Text(status.addHint)
                                .font(.caption)
                                .foregroundStyle(Theme.inkFaint)
                        }
                        Spacer()
                        if viewModel.status == status {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(viewModel.status == status ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var finishedDateSection: some View {
        if viewModel.status == .finished {
            Section {
                DatePicker("Date finished", selection: $viewModel.dateFinished, in: ...Date.now, displayedComponents: .date)
            } footer: {
                Text("Finished books are ordered by this date until you arrange the shelf yourself.")
            }
        }
    }

    private var optionalSection: some View {
        Section {
            LabeledContent("Pages") {
                TextField("300", text: $viewModel.pagesText)
                    .multilineTextAlignment(.trailing)
                    .focused($focusedField, equals: .pages)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
            }
            LabeledContent("Genre") {
                TextField("Unsorted", text: $viewModel.genre)
                    .multilineTextAlignment(.trailing)
            }
            TextField("A line to remember why you wanted it", text: $viewModel.blurb, axis: .vertical)
                .lineLimit(2...5)
        } header: {
            Text("Optional")
        } footer: {
            Text("Pages are used for progress and time estimates. Leave it blank and the shelf assumes 300.")
        }
    }

    private func save() {
        if viewModel.save() {
            dismiss()
        }
    }
}

private struct SearchResultRow: View {
    let result: OpenLibraryBook
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: result.thumbnailURL) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Theme.surfaceSunk.overlay {
                        Image(systemName: "book.closed")
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            }
            .frame(width: 40, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.accent)
            }
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        var parts: [String] = []
        if !result.author.isEmpty { parts.append(result.author) }
        if let year = result.firstPublished { parts.append(String(year)) }
        if let pages = result.pageCount { parts.append("\(pages) pages") }
        return parts.joined(separator: " · ")
    }
}

#Preview {
    AddBookView(shelf: .preview(), defaultStatus: .wantToRead)
}
