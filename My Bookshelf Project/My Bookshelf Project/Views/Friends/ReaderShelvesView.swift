import SwiftUI

/// Another reader's shelves, read-only: their books in order, with progress or rating and, for
/// finished books, their star rating and written review. No yearly goal, stats or
/// recommendations, nothing to edit and no "add to my shelf".
struct ReaderShelvesView: View {
    let reader: Reader
    let social: SocialViewModel

    @State private var mode: ShelfMode = .queue
    @State private var openBook: Book?
    @State private var isConfirmingUnfriend = false
    @State private var loadState: LoadState = .loading

    private enum LoadState {
        case loading
        case loaded(ReaderShelves)
        case failed(String)
    }

    /// Reloads whenever a different reader is opened, or when becoming friends makes the shelves readable.
    private var loadKey: String {
        "\(reader.id)-\(social.canViewShelves(of: reader))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                if social.canViewShelves(of: reader) {
                    Picker("Shelves", selection: $mode) {
                        ForEach(ShelfMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch loadState {
                    case .loading:
                        ProgressView("Loading shelves…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    case .failed(let message):
                        ContentUnavailableView {
                            Label("Couldn't load shelves", systemImage: "wifi.slash")
                        } description: {
                            Text(message)
                        } actions: {
                            Button("Try again") { Task { await load() } }
                        }
                    case .loaded(let loaded):
                        shelves(loaded)
                    }
                } else {
                    lockedNotice
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .screenLayout()
        }
        .background(Theme.pageBackground.ignoresSafeArea())
        .task(id: loadKey) { await load() }
        .refreshable { await load() }
        .navigationTitle("@\(reader.username)")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $openBook) { book in
            ReadOnlyBookSheet(book: book, ownerName: reader.username)
        }
        .confirmationDialog(
            "Unfriend @\(reader.username)?",
            isPresented: $isConfirmingUnfriend,
            titleVisibility: .visible
        ) {
            Button("Unfriend", role: .destructive) { social.unfriend(reader) }
        } message: {
            Text("You'll stop seeing each other's shelves unless the account is public.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            Avatar(reader: reader, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text("@\(reader.username)")
                    .font(.display(.title2))
                    .foregroundStyle(Theme.ink)
                Pill(text: reader.accessLabel + " account", style: reader.isPublic ? .genre : .plain)
            }
            Spacer(minLength: 8)
            relationshipButton
        }
        .card()
    }

    @ViewBuilder
    private var relationshipButton: some View {
        switch social.relationship(with: reader) {
        case .none:
            Button("Add friend", systemImage: "person.badge.plus") { social.sendRequest(to: reader) }
                .buttonStyle(.glassProminent)
        case .friend:
            Menu {
                Button("Unfriend", systemImage: "person.fill.xmark", role: .destructive) {
                    isConfirmingUnfriend = true
                }
            } label: {
                Label("Friends", systemImage: "checkmark")
            }
            .buttonStyle(.glass)
        case .incomingRequest:
            HStack {
                Button("Decline") { social.decline(reader) }
                    .buttonStyle(.glass)
                Button("Accept") { social.accept(reader) }
                    .buttonStyle(.glassProminent)
            }
        case .outgoingRequest:
            Button("Requested") { social.cancelRequest(to: reader) }
                .buttonStyle(.glass)
        }
    }

    private var lockedNotice: some View {
        ContentUnavailableView(
            "This account is private",
            systemImage: "lock.fill",
            description: Text("Only friends can see @\(reader.username)'s shelves. Send a friend request and, once they accept, you can read them.")
        )
        .frame(maxWidth: .infinity)
        .card()
    }

    // MARK: Shelves

    private func load() async {
        guard social.canViewShelves(of: reader) else { return }
        // Keep what is on screen while refreshing; only the first load shows the spinner.
        if case .failed = loadState { loadState = .loading }
        do {
            loadState = .loaded(try await social.shelves(of: reader))
        } catch is CancellationError {
            return
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    @ViewBuilder
    private func shelves(_ loaded: ReaderShelves) -> some View {
        switch mode {
        case .queue:
            ForEach(ReadingStatus.allCases) { status in
                let books = loaded.books.filter { $0.status == status }.sorted { Book.isOrderedBefore($0, $1) }
                shelf(title: status.label, status: status, books: books, emptyText: status.emptyMessage)
            }
        case .collection:
            if loaded.collections.isEmpty {
                Text("@\(reader.username) hasn't made any Collection shelves yet.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkFaint)
            }
            ForEach(loaded.collections) { collection in
                shelf(title: collection.name, status: nil, books: loaded.books(on: collection), emptyText: "Nothing on this shelf yet.")
            }
        }
    }

    private func shelf(title: String, status: ReadingStatus?, books: [Book], emptyText: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let status {
                    StatusDot(status: status)
                } else {
                    Image(systemName: "bookmark.fill")
                        .font(.subheadline)
                        .foregroundStyle(Theme.gold)
                }
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("\(books.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                if books.isEmpty {
                    Text(emptyText)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkFaint)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                    if index > 0 { Divider().overlay(Theme.line) }
                    Button { openBook = book } label: {
                        ReadOnlyBookRow(book: book)
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.ink.opacity(0.06), radius: 10, y: 4)
            )
        }
    }
}

/// One of someone else's books: cover, title, author, progress or rating, and their review.
struct ReadOnlyBookRow: View {
    let book: Book

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            BookCoverView(book: book, width: 52)

            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                Text(book.author)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                badge
                if book.status == .finished, let review = book.review {
                    Text(review)
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkFaint)
        }
        .padding(14)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var badge: some View {
        switch book.status {
        case .currentlyReading:
            HStack(spacing: 8) {
                ProgressBar(value: book.progress, height: 6)
                    .frame(maxWidth: 140)
                Text("\(book.progressPercent)%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
            }
        case .finished:
            if let rating = book.rating {
                StarRatingView(rating: rating, size: 12)
            }
        case .wantToRead:
            Text("\(book.pageCount) pages · \(book.genre)")
                .font(.caption)
                .foregroundStyle(Theme.inkFaint)
        }
    }
}

/// A friend's book up close. It only reads: no buttons to change or copy it.
struct ReadOnlyBookSheet: View {
    let book: Book
    let ownerName: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    BookCoverView(book: book, width: 150, showsProgress: book.status == .currentlyReading)

                    VStack(spacing: 4) {
                        Text(book.title)
                            .font(.display(.title2))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                        Text(book.author)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                    }

                    FlowLayout {
                        Pill(text: book.status.label, status: book.status)
                        Pill(text: book.genre, style: .genre)
                        Pill(text: ReadingFormat.pluralize(book.pageCount, "page"))
                    }

                    if book.status == .currentlyReading {
                        VStack(spacing: 6) {
                            ProgressBar(value: book.progress)
                            Text("\(book.progressPercent)% read")
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }

                    if book.status == .finished {
                        VStack(alignment: .leading, spacing: 10) {
                            if let rating = book.rating {
                                HStack {
                                    Text("@\(ownerName)'s rating")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(Theme.inkSoft)
                                    Spacer()
                                    StarRatingView(rating: rating, size: 18)
                                }
                            }
                            if let review = book.review {
                                Text(review)
                                    .font(.system(.body, design: .serif))
                                    .foregroundStyle(Theme.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text("No review written.")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.inkFaint)
                            }
                        }
                        .card()
                    }

                    if !book.blurb.isEmpty {
                        Text(book.blurb)
                            .font(.system(.body, design: .serif))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
                .screenLayout()
            }
            .background(Theme.pageBackground.ignoresSafeArea())
            .navigationTitle("@\(ownerName)'s book")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    let social = SocialViewModel()
    NavigationStack {
        ReaderShelvesView(reader: FakeReaders.directory[0], social: social)
    }
}
