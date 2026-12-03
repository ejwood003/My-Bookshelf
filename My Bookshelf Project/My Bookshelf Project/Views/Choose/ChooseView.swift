import SwiftUI

/// Screen 2 — what should I read? A shelf can only show a reader what they own. This screen
/// cuts the Want to Read shelf down to three books and says why each one suits them today.
struct ChooseView: View {
    @State private var viewModel: RecommendationsViewModel
    private let router: AppRouter

    init(shelf: BookshelfViewModel, router: AppRouter) {
        _viewModel = State(initialValue: RecommendationsViewModel(shelf: shelf))
        self.router = router
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    moodPicker
                        .padding(.horizontal, 16)

                    if viewModel.hasNothingWaiting {
                        nothingWaiting
                            .padding(.horizontal, 16)
                    } else {
                        Text(viewModel.result?.prompt ?? "")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSoft)
                            .padding(.horizontal, 20)

                        picksCarousel

                        Text(viewModel.footnote)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkFaint)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 32)
                .screenLayout()
            }
            .background(Theme.pageBackground.ignoresSafeArea())
            .toast($viewModel.toast)
            .navigationTitle("What to Read")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        withAnimation(.spring(duration: 0.45)) { viewModel.showOthers() }
                    } label: {
                        Label("Show me three others", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(!viewModel.canShowOthers)
                }
            }
            .onAppear { viewModel.refreshIfNeeded() }
        }
    }

    private var moodPicker: some View {
        Picker("I'm in the mood for", selection: Binding(
            get: { viewModel.mood },
            set: { mood in withAnimation(.spring(duration: 0.45)) { viewModel.select(mood) } }
        )) {
            ForEach(PickerMood.allCases) { mood in
                Text(mood.shortLabel).tag(mood)
            }
        }
        .pickerStyle(.segmented)
        .sensoryFeedback(.selection, trigger: viewModel.mood)
    }

    /// One card per pick, swiped sideways like a deck. Three fit across on iPad.
    private var picksCarousel: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(viewModel.picks) { pick in
                    PickCard(
                        pick: pick,
                        onStart: {
                            withAnimation(.spring(duration: 0.45)) { viewModel.startReading(pick) }
                        },
                        onSaveForLater: {
                            withAnimation(.spring(duration: 0.45)) { viewModel.saveForLater(pick) }
                        }
                    )
                    .containerRelativeFrame(.horizontal) { length, _ in
                        length > 700 ? (length - 32 - 28) / 3 : min(length - 56, 420)
                    }
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private var nothingWaiting: some View {
        ContentUnavailableView {
            Label("Nothing waiting to be read", systemImage: "books.vertical")
        } description: {
            Text("Every book you own is either open or finished. Time to visit a bookshop.")
        } actions: {
            Button("Back to my shelf") {
                router.selectedTab = .myBooks
            }
            .buttonStyle(.glass)
        }
        .card(padding: 8)
    }
}

/// One recommended book, with the single reason it was chosen and two ways to answer.
private struct PickCard: View {
    let pick: Recommendation
    let onStart: () -> Void
    let onSaveForLater: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BookCoverView(book: pick.book, width: 92)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 2) {
                Text(pick.book.title)
                    .font(.display(.title3))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(pick.book.author)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }

            FlowLayout {
                Pill(text: pick.book.genre, style: .genre)
                Pill(text: ReadingFormat.pluralize(pick.book.pageCount, "page"))
                Pill(text: pick.timeEstimate, style: .gold)
            }

            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pick.reasonHeadline)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                    Text(pick.reasonDetail)
                        .font(.footnote)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(Theme.accent)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.accentSoft.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if !pick.book.blurb.isEmpty {
                Text(pick.book.blurb)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            VStack(spacing: 4) {
                Button(action: onStart) {
                    Text("I'll read this")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)

                Button("Save for later", action: onSaveForLater)
                    .buttonStyle(.borderless)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
    }
}

#Preview {
    ChooseView(shelf: .preview(), router: AppRouter())
}
