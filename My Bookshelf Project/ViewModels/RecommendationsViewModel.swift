import Foundation
import Observation

/// Screen 2 — what should I read? Cuts the Want to Read shelf down to three books and
/// says why each one suits the reader today.
@Observable
final class RecommendationsViewModel {
    private(set) var mood: PickerMood = .anyMood
    private(set) var result: RecommendationSet?
    /// The confirmation shown after the reader answers a pick.
    var toast: ToastMessage?

    @ObservationIgnored private let shelf: BookshelfViewModel
    @ObservationIgnored private let engine: RecommendationEngine
    /// The shelf revision the current picks were built from.
    @ObservationIgnored private var builtFromRevision: Int?

    init(shelf: BookshelfViewModel, engine: RecommendationEngine = RecommendationEngine()) {
        self.shelf = shelf
        self.engine = engine
    }

    var picks: [Recommendation] {
        _ = shelf.revision
        return result?.picks ?? []
    }

    var hasNothingWaiting: Bool { result?.wantToReadCount == 0 }

    var footnote: String {
        "Narrowed down from the \(ReadingFormat.pluralize(result?.wantToReadCount ?? 0, "book")) on your Want to Read shelf."
    }

    /// "Show me three others" only makes sense when there are more books than picks.
    var canShowOthers: Bool {
        guard let result else { return false }
        return result.wantToReadCount > result.picks.count
    }

    // MARK: Actions

    /// Rebuilds the picks only if the shelf changed since they were made, so switching
    /// tabs doesn't reshuffle a list the reader was still looking at.
    func refreshIfNeeded() {
        if builtFromRevision != shelf.revision {
            refresh()
        }
    }

    func refresh() {
        deal()
    }

    /// "Show me three others": deals books other than the ones on screen.
    func showOthers() {
        deal(avoiding: Set(picks.map(\.book.id)))
    }

    func select(_ newMood: PickerMood) {
        guard newMood != mood else { return }
        mood = newMood
        refresh()
    }

    func startReading(_ pick: Recommendation) {
        shelf.setStatus(.currentlyReading, for: pick.book.id)
        refresh()
        toast = ToastMessage(text: "\(pick.book.title) was added to your reading shelf!")
    }

    /// Puts the book back for 12 hours and deals a fresh set.
    func saveForLater(_ pick: Recommendation) {
        shelf.skipForNow(pick.book.id)
        refresh()
        toast = ToastMessage(text: "\(pick.book.title) was saved for later", systemImage: "bookmark.fill")
    }

    private func deal(avoiding shown: Set<Book.ID> = []) {
        result = engine.recommend(from: shelf.books, mood: mood, avoiding: shown)
        builtFromRevision = shelf.revision
    }
}
