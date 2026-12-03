import Foundation

/// The starting collection a new reader sees. Dates stay relative to today so the shelf never looks stale.
enum SeedData {
    private struct SeedBook {
        let id: String
        let title: String
        let author: String
        let genre: String
        let pageCount: Int
        let status: ReadingStatus
        let blurb: String
        let moods: [String]
        let palette: CoverPalette
        let addedDaysAgo: Int
        var currentPage = 0
        var startedDaysAgo: Int?
        var finishedDaysAgo: Int?
        var rating: Int?
    }

    /// Seed books whose real cover ships in the asset catalog as "cover-<id>".
    static let bundledCoverIDs: Set<String> = Set(seedBooks.map(\.id))

    static func makeBookshelf(calendar: Calendar = .current, now: Date = .now) -> Bookshelf {
        let today = calendar.startOfDay(for: now)
        func daysAgo(_ days: Int?) -> Date? {
            days.flatMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        }

        let books = seedBooks.map { seed in
            Book(
                id: seed.id,
                title: seed.title,
                author: seed.author,
                genre: seed.genre,
                pageCount: seed.pageCount,
                status: seed.status,
                currentPage: seed.currentPage,
                blurb: seed.blurb,
                moods: seed.moods,
                coverPalette: seed.palette,
                coverImageURL: nil,
                dateAdded: daysAgo(seed.addedDaysAgo) ?? today,
                dateStarted: daysAgo(seed.startedDaysAgo),
                dateFinished: daysAgo(seed.finishedDaysAgo),
                rating: seed.rating,
                lastSkippedAt: nil,
                pageBeforeFinishing: nil
            )
        }

        return Bookshelf(
            readerName: "Ethan",
            goal: ReadingGoal(year: calendar.component(.year, from: now), targetBooks: 20),
            books: books
        )
    }

    private static let seedBooks: [SeedBook] = [
        // Currently reading
        SeedBook(
            id: "overstory", title: "The Overstory", author: "Richard Powers",
            genre: "Literary Fiction", pageCount: 502, status: .currentlyReading,
            blurb: "Nine strangers are drawn together by the trees that outlive them.",
            moods: ["sweeping", "thought-provoking"], palette: .moss, addedDaysAgo: 96,
            currentPage: 214, startedDaysAgo: 31
        ),
        SeedBook(
            id: "sweetgrass", title: "Braiding Sweetgrass", author: "Robin Wall Kimmerer",
            genre: "Nature Writing", pageCount: 390, status: .currentlyReading,
            blurb: "A botanist braids together Indigenous wisdom and plant science.",
            moods: ["quiet", "hopeful"], palette: .sage, addedDaysAgo: 140,
            currentPage: 88, startedDaysAgo: 12
        ),

        // Want to read
        SeedBook(
            id: "piranesi", title: "Piranesi", author: "Susanna Clarke",
            genre: "Fantasy", pageCount: 245, status: .wantToRead,
            blurb: "A man keeps careful notes on the endless halls of the House he lives in.",
            moods: ["quiet", "twisty"], palette: .indigo, addedDaysAgo: 58
        ),
        SeedBook(
            id: "remains-day", title: "The Remains of the Day", author: "Kazuo Ishiguro",
            genre: "Literary Fiction", pageCount: 258, status: .wantToRead,
            blurb: "An English butler retraces a lifetime of small, careful choices.",
            moods: ["quiet", "tender"], palette: .sand, addedDaysAgo: 210
        ),
        SeedBook(
            id: "klara", title: "Klara and the Sun", author: "Kazuo Ishiguro",
            genre: "Science Fiction", pageCount: 303, status: .wantToRead,
            blurb: "An artificial friend watches the family she hopes will choose her.",
            moods: ["tender", "thought-provoking"], palette: .amber, addedDaysAgo: 44
        ),
        SeedBook(
            id: "tomorrow", title: "Tomorrow, and Tomorrow, and Tomorrow", author: "Gabrielle Zevin",
            genre: "Contemporary Fiction", pageCount: 401, status: .wantToRead,
            blurb: "Two friends spend thirty years building games and missing each other.",
            moods: ["immersive", "tender"], palette: .teal, addedDaysAgo: 27
        ),
        SeedBook(
            id: "thursday-club", title: "The Thursday Murder Club", author: "Richard Osman",
            genre: "Mystery", pageCount: 382, status: .wantToRead,
            blurb: "Four retirees meet weekly to solve cold cases, then get a warm one.",
            moods: ["funny", "twisty"], palette: .rust, addedDaysAgo: 19
        ),
        SeedBook(
            id: "gentleman-moscow", title: "A Gentleman in Moscow", author: "Amor Towles",
            genre: "Historical Fiction", pageCount: 462, status: .wantToRead,
            blurb: "A count is sentenced to house arrest in a grand hotel for thirty years.",
            moods: ["cozy", "sweeping"], palette: .plum, addedDaysAgo: 163
        ),
        SeedBook(
            id: "sea-tranquility", title: "Sea of Tranquility", author: "Emily St. John Mandel",
            genre: "Science Fiction", pageCount: 255, status: .wantToRead,
            blurb: "A strange note of music repeats across five centuries.",
            moods: ["quiet", "twisty"], palette: .slate, addedDaysAgo: 9
        ),
        SeedBook(
            id: "educated", title: "Educated", author: "Tara Westover",
            genre: "Memoir", pageCount: 334, status: .wantToRead,
            blurb: "A woman raised off the grid in Idaho teaches herself all the way to Cambridge.",
            moods: ["unsettling", "thought-provoking"], palette: .clay, addedDaysAgo: 122
        ),
        SeedBook(
            id: "convenience-store", title: "Convenience Store Woman", author: "Sayaka Murata",
            genre: "Literary Fiction", pageCount: 163, status: .wantToRead,
            blurb: "Keiko has worked the same shop for eighteen years and would like everyone to stop asking why.",
            moods: ["funny", "unsettling"], palette: .ink, addedDaysAgo: 73
        ),
        SeedBook(
            id: "thinking-systems", title: "Thinking in Systems", author: "Donella H. Meadows",
            genre: "Nonfiction", pageCount: 240, status: .wantToRead,
            blurb: "A primer on why complicated problems push back when you poke them.",
            moods: ["brainy", "thought-provoking"], palette: .cocoa, addedDaysAgo: 35
        ),
        SeedBook(
            id: "cerulean-sea", title: "The House in the Cerulean Sea", author: "TJ Klune",
            genre: "Fantasy", pageCount: 396, status: .wantToRead,
            blurb: "A by-the-book caseworker is sent to inspect an orphanage of magical children.",
            moods: ["cozy", "hopeful"], palette: .teal, addedDaysAgo: 51
        ),
        SeedBook(
            id: "hobbit", title: "The Hobbit", author: "J.R.R. Tolkien",
            genre: "Fantasy", pageCount: 310, status: .wantToRead,
            blurb: "A comfortable hobbit is talked into an extremely uncomfortable adventure.",
            moods: ["adventurous", "cozy"], palette: .moss, addedDaysAgo: 365
        ),

        // Finished
        SeedBook(
            id: "hail-mary", title: "Project Hail Mary", author: "Andy Weir",
            genre: "Science Fiction", pageCount: 476, status: .finished,
            blurb: "A lone astronaut wakes with amnesia and one chance to save the sun.",
            moods: ["adventurous", "brainy"], palette: .amber, addedDaysAgo: 260,
            currentPage: 476, startedDaysAgo: 78, finishedDaysAgo: 64, rating: 5
        ),
        SeedBook(
            id: "circe", title: "Circe", author: "Madeline Miller",
            genre: "Mythology", pageCount: 393, status: .finished,
            blurb: "The witch of Aiaia tells her own version of the myth.",
            moods: ["sweeping", "immersive"], palette: .plum, addedDaysAgo: 300,
            currentPage: 393, startedDaysAgo: 118, finishedDaysAgo: 99, rating: 5
        ),
        SeedBook(
            id: "station-eleven", title: "Station Eleven", author: "Emily St. John Mandel",
            genre: "Science Fiction", pageCount: 333, status: .finished,
            blurb: "A travelling symphony keeps Shakespeare alive after the world ends.",
            moods: ["quiet", "hopeful"], palette: .slate, addedDaysAgo: 330,
            currentPage: 333, startedDaysAgo: 155, finishedDaysAgo: 139, rating: 5
        ),
        SeedBook(
            id: "night-circus", title: "The Night Circus", author: "Erin Morgenstern",
            genre: "Fantasy", pageCount: 387, status: .finished,
            blurb: "Two magicians are bound to a duel staged inside a circus that opens at nightfall.",
            moods: ["immersive", "cozy"], palette: .ink, addedDaysAgo: 280,
            currentPage: 387, startedDaysAgo: 196, finishedDaysAgo: 175, rating: 4
        ),
        SeedBook(
            id: "never-let-me-go", title: "Never Let Me Go", author: "Kazuo Ishiguro",
            genre: "Literary Fiction", pageCount: 288, status: .finished,
            blurb: "Three friends slowly understand what their boarding school was for.",
            moods: ["quiet", "unsettling"], palette: .sand, addedDaysAgo: 240,
            currentPage: 288, startedDaysAgo: 228, finishedDaysAgo: 214, rating: 5
        ),
        SeedBook(
            id: "anxious-people", title: "Anxious People", author: "Fredrik Backman",
            genre: "Contemporary Fiction", pageCount: 342, status: .finished,
            blurb: "A failed bank robbery turns into the world's most forgiving hostage situation.",
            moods: ["funny", "tender"], palette: .rust, addedDaysAgo: 190,
            currentPage: 342, startedDaysAgo: 44, finishedDaysAgo: 33, rating: 4
        ),
        SeedBook(
            id: "midnight-library", title: "The Midnight Library", author: "Matt Haig",
            genre: "Contemporary Fiction", pageCount: 288, status: .finished,
            blurb: "Between life and death is a library of every life you didn't live.",
            moods: ["hopeful", "thought-provoking"], palette: .indigo, addedDaysAgo: 150,
            currentPage: 288, startedDaysAgo: 21, finishedDaysAgo: 14, rating: 3
        ),
    ]
}
