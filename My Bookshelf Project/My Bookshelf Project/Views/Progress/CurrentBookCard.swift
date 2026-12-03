import SwiftUI

/// One open book: where the bookmark is and a slider to move it. Taking the slider to the last
/// page offers to finish the book.
struct CurrentBookCard: View {
    let book: Book
    let viewModel: ReadingProgressViewModel

    private var draftPage: Int { viewModel.draftPage(for: book) }
    private var hasUnsavedPage: Bool { viewModel.hasUnsavedPage(book) }
    /// Which note of the rising scale the bookmark is on, so dragging plays one note per step.
    private var toneStep: Int {
        Int((Double(draftPage) / Double(max(book.pageCount, 1)) * Double(SoundEffects.progressToneSteps)).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            progress
            if viewModel.isFinishing(book) {
                finishPrompt
            } else {
                actions
            }
        }
        .card()
        .animation(.spring(duration: 0.35), value: viewModel.isFinishing(book))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            BookCoverView(book: book, width: 76, showsProgress: true)
            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.display(.title3))
                    .foregroundStyle(Theme.ink)
                Text(book.author)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                FlowLayout {
                    Pill(text: book.genre, style: .genre)
                    if let started = book.dateStarted {
                        Pill(text: "Started \(ReadingFormat.shortDay(started))")
                    }
                }
                Text(viewModel.remainingText(for: book))
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(viewModel.draftPercent(for: book))%")
                    .font(.system(.title, design: .serif, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Spacer()
                Text("page \(draftPage) of \(book.pageCount)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.inkFaint)
            }

            HStack(spacing: 10) {
                pageNudge(systemImage: "minus", label: "Back one page", by: -1)
                ProgressSlider(
                    value: Binding(
                        get: { draftPage },
                        set: { viewModel.setDraftPage($0, for: book) }
                    ),
                    total: book.pageCount
                )
                .accessibilityLabel("Current page in \(book.title)")
                pageNudge(systemImage: "plus", label: "Forward one page", by: 1)
            }
            .onChange(of: toneStep) { _, step in
                SoundEffects.shared.play(.progressTone(step: step))
            }

            Text("Drag to where your bookmark is. Take it to the last page to finish the book.")
                .font(.caption)
                .foregroundStyle(Theme.inkFaint)
        }
    }

    private func pageNudge(systemImage: String, label: String, by delta: Int) -> some View {
        Button {
            viewModel.setDraftPage(draftPage + delta, for: book)
        } label: {
            Image(systemName: systemImage)
                .font(.footnote.weight(.bold))
                .frame(width: 30, height: 30)
                .background(Circle().fill(Theme.surfaceSunk))
                .foregroundStyle(Theme.inkSoft)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Group {
                if viewModel.isAtLastPage(book) {
                    Button("Finish Book", systemImage: "checkmark.circle.fill") {
                        viewModel.saveDraft(for: book)
                    }
                    .buttonStyle(.glassProminent)
                } else if hasUnsavedPage {
                    Button("Save Page \(draftPage)", systemImage: "bookmark.fill") {
                        viewModel.saveDraft(for: book)
                    }
                    .buttonStyle(.glassProminent)
                } else {
                    // Drops to a quiet style once there's nothing to save.
                    Button("Saved", systemImage: "checkmark") {}
                        .buttonStyle(.glass)
                        .disabled(true)
                }
            }
            .contentTransition(.symbolEffect(.replace))

            Button("+\(ReadingProgressViewModel.pageStep)") {
                withAnimation { viewModel.addPages(to: book) }
            }
            .buttonStyle(.glass)
            .disabled(draftPage >= book.pageCount)
            .accessibilityLabel("Add \(ReadingProgressViewModel.pageStep) pages")

            Spacer(minLength: 0)
        }
        .lineLimit(1)
    }

    private var finishPrompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How was it?")
                .font(.display(.headline))
                .foregroundStyle(Theme.ink)
            StarRatingView(rating: viewModel.pendingRating, size: 28) { viewModel.pendingRating = $0 }
            DatePicker(
                "Date finished",
                selection: Binding(get: { viewModel.pendingFinishDate }, set: { viewModel.pendingFinishDate = $0 }),
                in: ...Date.now,
                displayedComponents: .date
            )
            .font(.subheadline)
            .foregroundStyle(Theme.inkSoft)
            HStack(spacing: 8) {
                Button(viewModel.pendingRating > 0 ? "Finish & Rate" : "Finish Without Rating") {
                    withAnimation { viewModel.finish(book) }
                }
                .buttonStyle(.glassProminent)
                Spacer(minLength: 0)
                Button("Not Yet") {
                    viewModel.cancelFinishing()
                }
                .buttonStyle(.borderless)
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
    }
}
