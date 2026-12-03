import SwiftUI

/// The face of a deck card: the cover, standing on its own.
struct DeckCardFront: View {
    let book: Book

    var body: some View {
        GeometryReader { geometry in
            let coverWidth = min(geometry.size.width * 0.62, (geometry.size.height - 110) / 1.5)

            VStack(spacing: 14) {
                Spacer(minLength: 0)
                BookCoverView(book: book, width: max(coverWidth, 80), showsProgress: book.status == .currentlyReading)
                VStack(spacing: 4) {
                    Text(book.title)
                        .font(.display(.title3))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text(book.author)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                }
                Pill(text: book.status.label, style: .plain, status: book.status)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 12)
        .modifier(DeckCardBackground())
        .overlay(alignment: .topTrailing) {
            Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkFaint)
                .padding(14)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title) by \(book.author). \(book.status.label).")
    }
}

/// The back of a deck card: what the book is about, where it stands, and what to do next.
struct DeckCardBack: View {
    let book: Book
    let statusSentence: String
    let onStartReading: () -> Void
    let onToggleFinished: () -> Void
    let onMoveToWantToRead: () -> Void
    let onRate: (Int) -> Void
    let onReview: () -> Void
    let onAddToShelf: () -> Void
    /// Nil unless the deck was opened from a Collection shelf.
    let onRemoveFromShelf: (() -> Void)?
    let onDelete: () -> Void
    let onOpenProgress: () -> Void

    private var isFinished: Bool { book.status == .finished }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.display(.title2))
                        .foregroundStyle(Theme.ink)
                    Text(book.author)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                }

                FlowingPills(book: book)

                if !book.blurb.isEmpty {
                    Text(book.blurb)
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(statusSentence)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)

                if book.status == .currentlyReading {
                    ProgressBar(value: book.progress)
                }

                if isFinished {
                    HStack {
                        Text("Your rating")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer()
                        StarRatingView(rating: book.rating ?? 0, size: 18, onRate: onRate)
                    }
                    reviewSection
                }

                Divider().overlay(Theme.line)

                finishedToggle

                actions
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .modifier(DeckCardBackground())
    }

    /// The reader's own words about a finished book, or a nudge to write some.
    private var reviewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let review = book.review {
                Text("Your review")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.inkSoft)
                Text(review)
                    .font(.system(.callout, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Rate, review & date", systemImage: "square.and.pencil", action: onReview)
                .buttonStyle(.glass)
                .modifier(CardPill())
        }
    }

    /// The checklist control: tick to mark finished, untick to put it back.
    private var finishedToggle: some View {
        Button(action: onToggleFinished) {
            HStack(spacing: 12) {
                Image(systemName: isFinished ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(isFinished ? ReadingStatus.finished.tone : Theme.lineStrong)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFinished ? "Finished" : "Mark as finished")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Text(isFinished ? "Untick to mark it as not finished." : "Moves it to your Finished shelf.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkFaint)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isFinished ? .isSelected : [])
    }

    /// Only the moves that make sense from the shelf this book is on. Every one is a pill,
    /// lined up on the left.
    @ViewBuilder
    private var actions: some View {
        VStack(alignment: .leading, spacing: 8) {
            if book.status == .finished {
                Button("Add to shelf…", systemImage: "books.vertical", action: onAddToShelf)
                    .buttonStyle(.glass)
                    .modifier(CardPill())
            }

            switch book.status {
            case .wantToRead:
                Button("Start Reading", systemImage: "book") {
                    onStartReading()
                    onOpenProgress()
                }
                .buttonStyle(.glassProminent)
                .modifier(CardPill())
            case .currentlyReading:
                Button("Update Progress", systemImage: "chart.bar.fill", action: onOpenProgress)
                    .buttonStyle(.glassProminent)
                    .modifier(CardPill())
            case .finished:
                Button("Read It Again", systemImage: "arrow.counterclockwise") {
                    onStartReading()
                    onOpenProgress()
                }
                .buttonStyle(.glass)
                .modifier(CardPill())
            }

            if book.status != .wantToRead {
                Button("Move back to Want to Read", systemImage: "bookmark", action: onMoveToWantToRead)
                    .buttonStyle(.glass)
                    .modifier(CardPill())
            }

            if let onRemoveFromShelf {
                Button("Remove from shelf", systemImage: "minus.circle", action: onRemoveFromShelf)
                    .buttonStyle(.glass)
                    .modifier(CardPill())
            }

            Button(role: .destructive, action: onDelete) {
                Label("Delete from my books", systemImage: "trash")
                    .foregroundStyle(.red)
            }
            .buttonStyle(.glass)
            .modifier(CardPill())
        }
    }
}

/// Every button on a card is the same pill: capsule shaped, sized to its label.
private struct CardPill: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonBorderShape(.capsule)
            .controlSize(.large)
    }
}

private struct FlowingPills: View {
    let book: Book

    var body: some View {
        FlowLayout {
            Pill(text: book.genre, style: .genre)
            Pill(text: ReadingFormat.pluralize(book.pageCount, "page"))
            ForEach(book.moods, id: \.self) { Pill(text: $0) }
        }
    }
}

private struct DeckCardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.ink.opacity(0.18), radius: 18, y: 12)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Theme.lineStrong)
            )
    }
}
