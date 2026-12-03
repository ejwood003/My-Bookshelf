import SwiftUI

/// One book in the checklist layout: a tick box to mark it finished, and the rest of the row
/// to open its card.
struct ChecklistRow: View {
    let book: Book
    let onToggle: () -> Void
    let onOpen: () -> Void
    /// Non-nil while the reader is in Select mode: whether this row is ticked. The tick box then
    /// selects the book instead of marking it finished, and `onOpen` does the same.
    var selection: Bool?

    private var isFinished: Bool { book.status == .finished }

    var body: some View {
        HStack(spacing: 14) {
            if let selection {
                Button(action: onOpen) {
                    Image(systemName: selection ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(selection ? Theme.gold : Theme.lineStrong)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(selection ? "Deselect \(book.title)" : "Select \(book.title)")
            } else {
                Button(action: onToggle) {
                    Image(systemName: isFinished ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isFinished ? ReadingStatus.finished.tone : Theme.lineStrong)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(isFinished ? "Mark \(book.title) as not finished" : "Mark \(book.title) as finished")
                .sensoryFeedback(.impact(weight: .light), trigger: isFinished)
            }

            Button(action: onOpen) {
                HStack(spacing: 12) {
                    BookCoverView(book: book, width: 38)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(book.title)
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                            .strikethrough(isFinished, color: Theme.inkFaint)
                        Text(book.author)
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                        detail
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.inkFaint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var detail: some View {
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
                StarRatingView(rating: rating, size: 11)
            }
        case .wantToRead:
            Text("\(book.pageCount) pages · \(book.genre)")
                .font(.caption)
                .foregroundStyle(Theme.inkFaint)
        }
    }
}
