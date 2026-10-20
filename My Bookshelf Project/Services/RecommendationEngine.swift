import Foundation

/// Turns a Want to Read shelf into a short, explained shortlist. A shelf can only show a
/// reader what they own; the job here is to narrow that down to a handful of books and
/// say, in plain language, why each one is worth starting today.
struct RecommendationEngine {
    /// How long a "save for later" keeps a book out of the running.
    static let skipCooldown: TimeInterval = 12 * 60 * 60

    var calendar: Calendar = .current

    /// `avoiding` holds books the reader has just been shown. They drop below everything else,
    /// so asking for others really deals different books whenever the shelf has enough.
    func recommend(
        from books: [Book],
        mood: PickerMood,
        count: Int = 3,
        avoiding shown: Set<Book.ID> = [],
        now: Date = .now
    ) -> RecommendationSet {
        let unread = books.filter { $0.status == .wantToRead }

        guard !unread.isEmpty else {
            return RecommendationSet(
                mood: mood,
                prompt: "There's nothing on your Want to Read shelf yet. Add a book and we'll help you start it.",
                picks: [],
                wantToReadCount: 0
            )
        }

        let taste = TasteProfile(books: books)
        let today = calendar.startOfDay(for: now)

        // Books the reader just passed on drop to the bottom rather than disappearing, so a
        // short shelf still fills all three slots.
        let ranked = unread
            .map { book in (book, score(book, mood: mood, taste: taste, today: today) - skipPenalty(book, now: now) - (shown.contains(book.id) ? 500 : 0)) }
            .sorted { $0.1 > $1.1 }
            .prefix(count)

        // Reasons are assigned in score order, and each one is used at most once per set.
        // Three cards that all say "by an author you loved" would not help anyone choose.
        var usedReasons = Set<String>()
        let picks = ranked.map { entry in
            makeRecommendation(for: entry.0, mood: mood, taste: taste, today: today, usedReasons: &usedReasons)
        }

        return RecommendationSet(mood: mood, prompt: mood.prompt, picks: picks, wantToReadCount: unread.count)
    }

    // MARK: Taste

    private struct TasteProfile {
        var finishedByGenre: [String: Int] = [:]
        /// For each author, the single book the reader rated highest (4+ stars).
        var lovedBookByAuthor: [String: Book] = [:]
        var topGenre: String?

        init(books: [Book]) {
            let finished = books.filter { $0.status == .finished }
            for book in finished {
                finishedByGenre[book.genre, default: 0] += 1

                let rating = book.rating ?? 0
                guard rating >= 4 else { continue }
                if let existing = lovedBookByAuthor[book.author], (existing.rating ?? 0) >= rating { continue }
                lovedBookByAuthor[book.author] = book
            }

            var topCount = 0
            for book in finished {
                let count = finishedByGenre[book.genre] ?? 0
                if count > topCount {
                    topGenre = book.genre
                    topCount = count
                }
            }
        }
    }

    // MARK: Scoring

    private func daysBetween(_ from: Date, _ to: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: to).day ?? 0
    }

    /// Peaks around 300 pages — long enough to sink into, short enough to finish.
    private func lengthComfort(_ pageCount: Int) -> Double {
        max(0, 30 - abs(Double(pageCount) - 300) / 10)
    }

    private func skipPenalty(_ book: Book, now: Date) -> Double {
        guard let skipped = book.lastSkippedAt else { return 0 }
        return now.timeIntervalSince(skipped) < Self.skipCooldown ? 1000 : 0
    }

    private func score(_ book: Book, mood: PickerMood, taste: TasteProfile, today: Date) -> Double {
        // A small jitter keeps "Show me three others" from returning an identical list when
        // several books score the same.
        let jitter = Double.random(in: 0..<4)
        let daysWaiting = Double(daysBetween(book.dateAdded, today))
        let finishedInGenre = Double(taste.finishedByGenre[book.genre] ?? 0)
        let lovedAuthor = taste.lovedBookByAuthor[book.author] != nil

        switch mood {
        case .shortRead:
            // Shorter is better, with a firm preference for anything under ~250 pages.
            return 400 - Double(book.pageCount) + jitter
        case .familiar:
            // Reward authors the reader has already enjoyed, then familiar genres.
            return (lovedAuthor ? 60 : 0) + finishedInGenre * 18 + jitter
        case .surprise:
            // Reward the genres the reader has spent the least time in.
            return 60 - finishedInGenre * 20 + (lovedAuthor ? -15 : 10) + jitter
        case .anyMood:
            // Balanced: books that have waited a while, are a comfortable length, and lean
            // towards genres the reader tends to finish.
            return min(daysWaiting / 6, 40) + lengthComfort(book.pageCount) + finishedInGenre * 6 + jitter
        }
    }

    // MARK: Reasons

    private struct Reason {
        let key: String
        let headline: String
        let detail: String
    }

    /// Every true thing worth saying about this book, strongest first. A reason the reader
    /// recognises as accurate is what makes the shortlist trustworthy.
    private func reasons(for book: Book, mood: PickerMood, taste: TasteProfile, today: Date) -> [Reason] {
        let duration = ReadingFormat.duration(minutes: book.minutesRemaining)
        let daysWaiting = daysBetween(book.dateAdded, today)
        let genreLower = book.genre.lowercased()
        let finishedInGenre = taste.finishedByGenre[book.genre] ?? 0
        var reasons: [Reason] = []

        if mood == .surprise {
            if finishedInGenre == 0 {
                reasons.append(Reason(
                    key: "genre-new:\(book.genre)",
                    headline: "A genre you haven't tried",
                    detail: "Nothing in \(book.genre) has made it off your shelf yet. This one is \(duration)."
                ))
            } else {
                reasons.append(Reason(
                    key: "genre-light:\(book.genre)",
                    headline: "A change of pace",
                    detail: "You've only finished \(ReadingFormat.pluralize(finishedInGenre, "\(genreLower) book")), so this would be a shift."
                ))
            }
        } else if let loved = taste.lovedBookByAuthor[book.author] {
            reasons.append(Reason(
                key: "author:\(book.author)",
                headline: "By an author you loved",
                detail: "You gave \(loved.title) \(ReadingFormat.starPhrase(loved.rating)), and this is \(book.author) again."
            ))
        }

        if mood == .shortRead {
            // The headline is pitched at the actual length so three short books don't all come
            // back saying exactly the same thing.
            let headline = book.pageCount < 200
                ? "An evening or two"
                : book.pageCount < 280 ? "Finishes quickly" : "Shorter than most of your shelf"
            reasons.append(Reason(
                key: "short:\(book.id)",
                headline: headline,
                detail: "\(book.pageCount) pages, \(duration) — one of the quickest things waiting on your shelf."
            ))
        }

        if let topGenre = taste.topGenre, book.genre == topGenre {
            reasons.append(Reason(
                key: "top-genre",
                headline: "Your most-read genre",
                detail: "\(book.genre) is what you finish most — \(taste.finishedByGenre[topGenre] ?? 0) of them so far."
            ))
        }

        if finishedInGenre == 0 && mood != .surprise {
            reasons.append(Reason(
                key: "genre-new:\(book.genre)",
                headline: "A corner of the shelf you haven't read",
                detail: "You own it but haven't finished any \(genreLower) yet."
            ))
        }

        if daysWaiting >= 90 {
            reasons.append(Reason(
                key: "waiting",
                headline: "Waiting the longest",
                detail: "It's been on your shelf since \(ReadingFormat.monthYear(book.dateAdded)). \(ReadingFormat.capitalizingFirst(duration)) would clear it."
            ))
        }

        if book.pageCount <= 260 {
            reasons.append(Reason(
                key: "short-generic",
                headline: "A short one",
                detail: "\(book.pageCount) pages, \(duration) — easy to actually finish this week."
            ))
        }

        if let firstMood = book.moods.first {
            reasons.append(Reason(
                key: "mood:\(firstMood)",
                headline: "Something \(firstMood)",
                detail: "You shelved this one as \(book.moods.joined(separator: " and ")). \(ReadingFormat.capitalizingFirst(duration))."
            ))
        }

        // Always last, and always unique, so the list can never come up empty.
        reasons.append(Reason(
            key: "default:\(book.id)",
            headline: "Ready when you are",
            detail: "\(book.pageCount) pages of \(genreLower), \(duration)."
        ))

        return reasons
    }

    private func makeRecommendation(
        for book: Book,
        mood: PickerMood,
        taste: TasteProfile,
        today: Date,
        usedReasons: inout Set<String>
    ) -> Recommendation {
        let candidates = reasons(for: book, mood: mood, taste: taste, today: today)

        // Take the strongest reason that hasn't already been used in this set; the last
        // candidate is always book-specific, so there is guaranteed to be something left.
        let reason = candidates.first { !usedReasons.contains($0.key) } ?? candidates[candidates.count - 1]
        usedReasons.insert(reason.key)

        return Recommendation(
            book: book,
            reasonHeadline: reason.headline,
            reasonDetail: reason.detail,
            timeEstimate: ReadingFormat.duration(minutes: book.minutesRemaining)
        )
    }
}
