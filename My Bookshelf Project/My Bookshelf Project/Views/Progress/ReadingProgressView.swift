import SwiftUI

/// Screen 3 — what am I reading? What happens after a book is chosen: one honest number per
/// book, and a year's worth of finished books to show for it.
struct ReadingProgressView: View {
    @State private var viewModel: ReadingProgressViewModel
    private let shelf: BookshelfViewModel
    private let router: AppRouter

    init(shelf: BookshelfViewModel, router: AppRouter) {
        self.shelf = shelf
        self.router = router
        _viewModel = State(initialValue: ReadingProgressViewModel(shelf: shelf))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    // Side by side when there's room (iPad, landscape); stacked on a phone held upright.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 20) {
                            currentBooks
                                .frame(minWidth: 400)
                            GoalCard(viewModel: viewModel)
                                .frame(width: 320)
                        }
                        VStack(alignment: .leading, spacing: 28) {
                            GoalCard(viewModel: viewModel)
                            currentBooks
                        }
                    }

                    if !viewModel.finishedBooks.isEmpty {
                        finishedSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .screenLayout()
            }
            .background(Theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Progress")
            .navigationDestination(item: $viewModel.deck) { request in
                BookDeckView(shelf: shelf, request: request) {
                    viewModel.deck = nil
                }
            }
        }
    }

    private var currentBooks: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Currently Reading", status: .currentlyReading, subtitle: viewModel.readingSummary)

            if viewModel.readingBooks.isEmpty {
                ContentUnavailableView {
                    Label("No book open right now", systemImage: "book")
                } description: {
                    Text("Pick one and it'll show up here with a progress bar you can keep nudging along.")
                } actions: {
                    Button("Choose My Next Book") {
                        router.selectedTab = .choose
                    }
                    .buttonStyle(.glassProminent)
                }
                .card(padding: 8)
            } else {
                ForEach(viewModel.readingBooks) { book in
                    CurrentBookCard(book: book, viewModel: viewModel)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .animation(.spring(duration: 0.45), value: viewModel.readingBooks.map(\.id))
    }

    private var finishedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Recently Finished",
                status: .finished,
                subtitle: ReadingFormat.pluralize(viewModel.finishedBooks.count, "book")
            ) {
                if viewModel.hasMoreFinished {
                    Button(viewModel.showsAllFinished ? "Show Less" : "See All") {
                        withAnimation { viewModel.showsAllFinished.toggle() }
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }

            // One grouped list, rows separated by hairlines, the way Settings and Music group items.
            VStack(spacing: 0) {
                ForEach(Array(viewModel.visibleFinishedBooks.enumerated()), id: \.element.id) { index, book in
                    if index > 0 {
                        Divider().padding(.leading, 78)
                    }
                    FinishedRow(
                        book: book,
                        onOpen: { viewModel.openDeck(at: book) },
                        onReopen: {
                            withAnimation(.spring(duration: 0.45)) { viewModel.reopen(book) }
                        }
                    )
                }
            }
            .card(padding: 0)
        }
    }
}

/// A finished book, with a way to say "actually, I haven't finished this".
private struct FinishedRow: View {
    let book: Book
    let onOpen: () -> Void
    let onReopen: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onOpen) {
                HStack(spacing: 14) {
                    BookCoverView(book: book, width: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(book.title)
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text(book.author)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            if let rating = book.rating {
                                StarRatingView(rating: rating, size: 11)
                            }
                            if let finished = book.dateFinished {
                                Text(ReadingFormat.shortDay(finished))
                                    .font(.caption)
                                    .foregroundStyle(Theme.inkFaint)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onReopen) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(ReadingStatus.finished.tone)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mark \(book.title) as not finished")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contextMenu {
            Button("Mark as not finished", systemImage: "arrow.uturn.backward", action: onReopen)
        }
    }
}

#Preview {
    ReadingProgressView(shelf: .preview(), router: AppRouter())
}
