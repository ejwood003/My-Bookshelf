# My Bookshelf

An iOS app for keeping track of the books you own: what you're reading, what's waiting on the shelf, and what you've finished. It's a SwiftUI rebuild of the [MyBookshelf web app](https://github.com/ejwood003/MyBookshelf-Project), organized with MVVM, for IS 543 Project 1 (Option B).

- **Platform:** iOS 27 and iPadOS 27 (also runs on visionOS), portrait and landscape
- **Built with:** Swift, SwiftUI, Observation, AVFAudio, Xcode 27
- **Home screen name:** My Bookshelf

## Running it

1. Open `My Bookshelf Project.xcodeproj` in Xcode 27.
2. Choose an iPhone or iPad simulator (or a device) and press Run.

The app starts with a sample collection of 21 books, with real covers bundled in the app. To get back to it at any time, use **⋯ → Restore sample shelf** on My Books. Searching Open Library when adding a book needs an internet connection; everything else works offline.

## The three screens

### My Books
- A wooden bookcase with three shelves: **Currently Reading**, **Want to Read** and **Finished**. Each shelf scrolls sideways and shows real book covers. Reading books show a progress badge, and finished books show their star rating.
- **Drag and drop:** press and hold a book, then drag it onto another shelf to move it. VoiceOver users get "Move to…" actions instead.
- **Add a book** with **+** on any shelf. Search Open Library to fill in the title, author, page count, genre, cover and summary, or type them yourself.
- **Shuffle** rearranges every shelf at random, with an animation each time. The sort menu also offers Most relevant, Title and Author.
- **Checklist layout** (from the ⋯ menu) lists every book with a checkbox. Tick to mark a book finished, untick to undo, and swipe for more actions.
- A "Continue reading" card, a "Choose my next book" shortcut, and collection stats (owned, reading, to read, read this year).

### Book cards
Tap any book to open its shelf as a deck of cards.
- Tap a card to **flip** it from the cover to an overview: summary, status, rating and actions.
- Move between books with **Previous / Next**, by swiping, or with the arrow keys. The toolbar button **shuffles** the deck.
- From a card you can start reading, mark a book finished or not finished, rate it, or read it again.

### What to Read
- Picks **three books** from the Want to Read shelf and gives the reason for each one, such as "Waiting the longest" or "A short read".
- A mood picker changes the picks: Anything, Short, Familiar or Surprise.
- **I'll read this** moves the book to Currently Reading. **Save for later** hides it from the picks for 12 hours. Both show a confirmation message at the bottom.
- The top-right button deals three different books.

### Progress
- A **yearly reading goal** ring, showing whether you're ahead of or behind pace. Tap Change Goal to adjust it.
- One card per book you're reading, with a **draggable progress bar** that plays a rising tone as it moves, ±1 page buttons, +25 pages, and Save Page.
- Tapping **Finished** asks for an optional star rating. Saving the last page finishes the book directly. Either way it celebrates with confetti and a confetti sound.
- A list of finished books, each with **Mark as not finished**.

### Sound and feel
- **Page turn** when a card flips or the deck moves. This is a recorded MP3 in `Sounds/`.
- **Four-note chime** when a book is finished outside the Progress screen.
- **Confetti pop** when a book is finished on the Progress screen.
- **Rising tones** from the progress bar.
- Haptics on flips, moves, ratings and mood changes.
- Sounds can be turned off in **⋯ → Sound effects**. They also follow the silent switch and mix with any music that's playing.

## How the rubric is covered

| Requirement | Where |
| --- | --- |
| Multiple views and flows, list, description, media | Three tabs, book card deck, Add Book sheet; shelves and checklist lists; overviews on card backs; covers and sound |
| Short overview, mark complete | Card back overview; "Mark as finished" |
| Animation on tapping a record | 3D card flip (`FlipCard`) |
| Forward and back between records | Previous / Next, swipe and arrow keys in the deck |
| Shuffle | My Books toolbar and the deck toolbar |
| Checklist | Checklist layout on My Books |
| Easy to see progress | Progress tab, collection stats, progress badges on covers |
| Mark as not completed | Untick in the checklist, "Not finished" swipe, "Mark as not finished" on Progress, card back toggle |
| Persistent across launches | JSON file in Application Support (`bookshelf-v1.json`); layout and sound settings in UserDefaults |
| Portrait and landscape, any device | iPhone and iPad layouts adapt by size class; iPad in all four orientations |
| App icon and name | `AppIcon` asset, display name "My Bookshelf" |
| iOS 27, no errors or warnings | Deployment target 27.0; builds clean |
| "A" features | Open Library search and covers, recommendation engine, drag and drop, sound effects (recorded and synthesized), confetti, reading goal, haptics, VoiceOver support |

## Architecture (MVVM)

```
My Bookshelf Project/
├── MyApp.swift              App entry; creates the shared BookshelfViewModel
├── Models/                  Plain value types: Book, Bookshelf, ReadingStatus, Recommendation, SeedData
├── Services/                Work done outside the UI
│   ├── BookshelfRepository  Saves and loads the shelf as JSON
│   ├── OpenLibraryService   Book search, summaries and cover URLs
│   ├── RecommendationEngine Scores Want to Read books and explains each pick
│   └── SoundEffects         AVAudioEngine playback of the page turn and synthesized sounds
├── ViewModels/              @Observable classes, one per screen
│   ├── BookshelfViewModel   The single source of truth: every change goes through here and is saved
│   ├── MyBooksViewModel, BookDeckViewModel, RecommendationsViewModel,
│   │   ReadingProgressViewModel, AddBookViewModel
│   └── AppRouter            Which tab is showing
├── Views/                   SwiftUI only: MyBooks, Deck, Choose, Progress, AddBook, Components, Theme
├── Utilities/               Formatting helpers and a seeded random generator
├── Sounds/                  The page-turn recording
└── Assets.xcassets          App icon, accent color and the 21 bundled covers
```

- **Models** hold the rules about books. For example, finishing a book sets its page to the last page and remembers where the bookmark was, so "not finished" can put it back.
- **View models** turn those rules into what each screen needs. They never import SwiftUI.
- **Views** draw, and pass the user's actions to their view model.
- `BookshelfViewModel` is shared by every screen, so a change on one tab shows up on the others straight away.

## Reflection

### What I did well

I really liked working on this project, and I'm proud of the product I made. Overall, building the app itself went well. Because of the effort I put into the design with the help of AI, I think the UI looks really polished: the wooden bookcase with real covers, the card flip, the sounds and the confetti. It feels like a real iOS app rather than a web page squeezed onto a phone. It also keeps the three ideas from my original web app (My Books, What to Read and Progress) while adding things the web version didn't have, like drag and drop and a checklist.

### What I didn't do so well

I mostly went into this project blind with AI, hoping it could solve errors when I came across them. When warnings showed up, like the audio and layout warnings near the end, I relied on the AI to work out why they happened and how to fix them, rather than understanding the problem myself first. Next time I want to plan the app's structure up front, read and understand the code as it's written, and test on real devices as I go, so I'm not depending on AI to catch problems for me.

## Credits

- Book data, summaries and covers: [Open Library](https://openlibrary.org).
- Page-turn sound: `freesound_community-pageturn-102978.mp3`.
- The chime, confetti and slider tones are generated in code. The bookcase wood grain is drawn in code.
