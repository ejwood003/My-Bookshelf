import SwiftUI

/// Pages through the books on one shelf as cards. Tap a card to flip it from its cover to
/// its overview; use the arrows or swipe to move between books.
struct BookDeckView: View {
    @State private var viewModel: BookDeckViewModel
    @Environment(\.dismiss) private var dismiss
    private let shelf: BookshelfViewModel
    private let onOpenProgress: () -> Void

    init(shelf: BookshelfViewModel, request: DeckRequest, onOpenProgress: @escaping () -> Void) {
        self.shelf = shelf
        _viewModel = State(initialValue: BookDeckViewModel(shelf: shelf, request: request))
        self.onOpenProgress = onOpenProgress
    }

    var body: some View {
        GeometryReader { geometry in
            let isWide = geometry.size.width > geometry.size.height * 1.1
            let layout = isWide ? AnyLayout(HStackLayout(spacing: 28)) : AnyLayout(VStackLayout(spacing: 18))

            layout {
                card(in: geometry.size, isWide: isWide)
                controls
                    .frame(maxWidth: isWide ? 220 : .infinity)
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.pageBackground.ignoresSafeArea())
        .navigationTitle(viewModel.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    withAnimation(.spring(duration: 0.45)) { viewModel.shuffle() }
                } label: {
                    Label("Shuffle deck", systemImage: "shuffle")
                }
                .disabled(!viewModel.canShuffle)
            }
        }
        .deleteBooksConfirmation($viewModel.booksPendingDeletion) { books in
            withAnimation(.spring(duration: 0.45)) {
                for book in books { viewModel.delete(book) }
            }
            if viewModel.isEmpty { dismiss() }
        }
        .sheet(item: $viewModel.bookAddingToShelf) { book in
            AddToShelfSheet(shelf: shelf, bookID: book.id)
        }
        .sheet(item: $viewModel.bookBeingReviewed) { book in
            ReviewEditorSheet(shelf: shelf, bookID: book.id)
        }
        .onChange(of: viewModel.isFlipped) { SoundEffects.shared.play(.pageFlip) }
        .onChange(of: viewModel.index) { SoundEffects.shared.play(.pageFlip) }
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.isFlipped)
        .sensoryFeedback(.selection, trigger: viewModel.index)
    }

    // MARK: Card

    /// Only offered when the deck was opened from a Collection shelf.
    private var removeFromShelfAction: (() -> Void)? {
        guard viewModel.shelfID != nil else { return nil }
        return { viewModel.removeFromShelf() }
    }

    @ViewBuilder
    private func card(in size: CGSize, isWide: Bool) -> some View {
        let controlsSpace: CGFloat = isWide ? 0 : 150
        let maxHeight = max(size.height - 40 - controlsSpace, 200)
        let maxWidth = isWide ? min(size.width - 300, 520) : min(size.width - 40, 440)
        // GeometryReader can report a zero size on its first pass, which would make maxWidth negative.
        let cardWidth = max(maxWidth, 240)
        let cardSize = CGSize(width: cardWidth, height: min(maxHeight, cardWidth * 1.45))

        if let book = viewModel.currentBook {
            FlipCard(isFlipped: viewModel.isFlipped) {
                DeckCardFront(book: book)
            } back: {
                DeckCardBack(
                    book: book,
                    statusSentence: viewModel.statusSentence(for: book),
                    onStartReading: viewModel.startReading,
                    onToggleFinished: viewModel.toggleFinished,
                    onMoveToWantToRead: viewModel.moveToWantToRead,
                    onRate: viewModel.rate,
                    onReview: viewModel.beginReview,
                    onAddToShelf: viewModel.beginAddingToShelf,
                    onRemoveFromShelf: removeFromShelfAction,
                    onDelete: viewModel.requestDeletion,
                    onOpenProgress: onOpenProgress
                )
            }
            .frame(width: cardSize.width, height: cardSize.height)
            .contentShape(Rectangle())
            .onTapGesture { viewModel.flip() }
            .simultaneousGesture(swipeGesture)
            .id(book.id)
            .transition(cardTransition)
            .accessibilityAction(named: viewModel.isFlipped ? "Show cover" : "Show overview") { viewModel.flip() }
        } else {
            ContentUnavailableView("This book is no longer on your shelf", systemImage: "books.vertical")
                .frame(width: cardSize.width, height: cardSize.height)
        }
    }

    private var cardTransition: AnyTransition {
        let forward = viewModel.direction == .forward
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let horizontal = value.translation.width
                guard abs(horizontal) > abs(value.translation.height), abs(horizontal) > 60 else { return }
                withAnimation(.spring(duration: 0.45)) {
                    if horizontal < 0 {
                        viewModel.showNext()
                    } else {
                        viewModel.showPrevious()
                    }
                }
            }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 14) {
            Text(viewModel.positionText)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(Theme.inkSoft)
                .contentTransition(.numericText())

            HStack(spacing: 14) {
                Button {
                    withAnimation(.spring(duration: 0.45)) { viewModel.showPrevious() }
                } label: {
                    Label("Previous", systemImage: "chevron.left")
                }
                .buttonStyle(.glass)
                .controlSize(.large)
                .disabled(!viewModel.canGoBack)
                .keyboardShortcut(.leftArrow, modifiers: [])

                Button {
                    withAnimation(.spring(duration: 0.45)) { viewModel.showNext() }
                } label: {
                    Label("Next", systemImage: "chevron.right")
                        .labelStyle(TrailingIconLabelStyle())
                }
                .buttonStyle(.glass)
                .controlSize(.large)
                .disabled(!viewModel.canGoForward)
                .keyboardShortcut(.rightArrow, modifiers: [])
            }

            Text(viewModel.isFlipped ? "Tap the card to see the cover again." : "Tap the card to flip it over.")
                .font(.footnote)
                .foregroundStyle(Theme.inkFaint)
                .multilineTextAlignment(.center)
        }
    }
}

/// Puts the icon after the title, for "Next ›".
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.title
            configuration.icon
        }
    }
}

#Preview {
    let shelf = BookshelfViewModel.preview()
    let books = shelf.books(on: .wantToRead)
    NavigationStack {
        BookDeckView(
            shelf: shelf,
            request: DeckRequest(title: "Want to Read", bookIDs: books.map(\.id), startID: books[0].id),
            onOpenProgress: {}
        )
    }
}
