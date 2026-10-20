import SwiftUI

/// The open book furthest along, with one tap to pick it back up.
struct UpNextCard: View {
    let book: Book
    let onContinue: () -> Void

    var body: some View {
        Button(action: onContinue) {
            HStack(spacing: 14) {
                BookCoverView(book: book, width: 58, showsProgress: true)

                VStack(alignment: .leading, spacing: 6) {
                    Text("CONTINUE READING")
                        .font(.caption2.weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(ReadingStatus.currentlyReading.tone)
                    Text(book.title)
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    ProgressBar(value: book.progress, height: 6)
                    Text("\(book.progressPercent)% · \(ReadingFormat.duration(minutes: book.minutesRemaining)) left")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.inkFaint)
                }

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
            .card(padding: 14)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("Continue reading \(book.title), \(book.progressPercent) percent read")
    }
}

/// The screen's one loud action: the way out of "I own too many books to choose".
struct ChooseNextCard: View {
    let onChoose: () -> Void

    var body: some View {
        Button(action: onChoose) {
            HStack(spacing: 14) {
                Image(systemName: "sparkles")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Theme.inkInverse))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Choose my next book")
                        .font(.headline)
                    Text("Three picks from your Want to Read shelf, each with a reason.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkInverse.opacity(0.85))
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(Theme.inkInverse)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.inkInverse.opacity(0.8))
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.accent, Color(hex: 0x7A3A20)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: Theme.accent.opacity(0.3), radius: 10, y: 5)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// Cards shrink slightly under a finger, the way tappable tiles do across iOS.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}
