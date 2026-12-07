# My Bookshelf

An iOS app for keeping track of the books you own: what you're reading, what's waiting on the shelf, and what you've finished. It's a SwiftUI rebuild of the [MyBookshelf web app](https://github.com/ejwood003/MyBookshelf-Project), organized with MVVM, for IS 543 Project 1 (Option B).

- **Platform:** iOS 27 and iPadOS 27 (also runs on visionOS), portrait and landscape
- **Built with:** Swift, SwiftUI, Observation, AVFAudio, Xcode 27
- **Home screen name:** My Bookshelf

## Running it

1. Open `My Bookshelf Project.xcodeproj` in Xcode 27.
2. Choose an iPhone or iPad simulator (or a device) and press Run.

**Project 2.** The app now uses real accounts and a hosted Supabase database. See the [project README](../../README.md) for how to add the `Secrets.plist` the app needs. Without that file it runs in demo mode: no server, nothing saved, made-up friends, and any email and password sign in.

- **Create account** with an email, a unique username and a password of at least 8 characters. You are asked once: **Start with a sample shelf (21 books)** or **Start empty**.
- **Sign in** from any device and your books, shelves and goal are there.
- **Sign out** is on the Profile tab and clears this device's copy.
- **Change password** is on the Profile tab. It asks for the current password and the new one twice (8 characters or more, different from the old one).
- **Delete account** is at the bottom of the Profile tab. It asks for your password, then permanently erases the account, books, shelves, reviews, friendships and login from the server (a real delete, nothing is kept). It needs `supabase/migrations/0005_delete_account.sql` to have been run.

Searching Open Library and saving changes both need an internet connection. Without one the app shows your last-loaded shelf and says so.

### Prototype additions
- **Queue / Collection** switch at the top of My Books. Queue is the three reading shelves. Collection holds shelves you name yourself for finished books: create, rename, delete, drag books into a new order, and add a finished book to any shelf from its long-press menu, swipe, or card.
- **Delete from my books** (replaces "Remove from Collection") and, on a Collection shelf, **Remove from shelf**, which keeps the book. **Select** (⋯ menu) lets you tick several books and act on all of them with one confirmation that names the count.
- **Rating and review** on finished books, from the back of the card or the long-press menu (up to 1,000 characters).
- **Friends** tab: search by username, send / accept / decline requests, and read a friend's shelves read-only. Public accounts can be read by any signed-in reader; private ones only by friends. iPad uses a two-column layout.
- **Adding to a Collection shelf:** tap + on a shelf (or ⋯ > Add books…) and tick books from My Books, or add a new one. A book that isn't finished yet is marked finished, after you confirm.
- **Where a book lands:** a new book goes to the front of Want to Read or Currently Reading, and any book that starts being read (from the Add Book sheet, a drag, a menu, What to Read or the Progress screen) goes to the front of Currently Reading. Books added to a Collection shelf go at the end.
- **Date finished:** choose it when you add a finished book or finish a book on the Progress screen, and change it later from a book's menu (Rate, review & date…). The Finished shelf starts in order of that date, newest first, until you arrange it yourself. The date also decides which year's goal the book counts toward.
- **Reordering:** drag books to a new order on any Queue or Collection shelf (the Progress screen follows the Queue order), and move Collection shelves up and down from **⋯ > Reorder shelves…**.
- **Profile** tab: public/private toggle, change password, sign out and delete account.

## The three screens

### My Books
- A wooden bookcase with three shelves: **Currently Reading**, **Want to Read** and **Finished**. Each shelf scrolls sideways and shows real book covers. Reading books show a progress badge, and finished books show their star rating.
- **Drag and drop:** press and hold a book, then drag it onto another shelf to move it. VoiceOver users get "Move to…" actions instead.
- **Add a book** with **+** on any shelf. Search Open Library to fill in the title, author, page count, genre, cover and summary, or type them yourself.
- **Delete a book** by pressing and holding its cover and choosing **Delete from my books**, by swiping left on it in the checklist, or from the back of its card. The app always asks first, then confirms with a message at the bottom.
- **Sorting:** the ⋯ menu's **Sort all shelves by** (My Order, Author, Title) works on both the Queue and the Collection page. Each shelf also has its own **Sort by** in its ⋯ menu: Want to Read offers My Order, Author and Title; Currently Reading adds Progress; the Finished shelf and every Collection shelf add Rating and Date Finished. A shelf you've sorted shows "by Title" (or similar) next to its name, and dragging a book on it switches it back to My Order.
- **Checklist layout** (from the ⋯ menu) lists every book with a checkbox. Tick to mark a book finished, untick to undo, and swipe for more actions.
- A "Continue reading" card, a "Choose my next book" shortcut, and collection stats (owned, reading, to read, read this year).

### Book cards
Tap any book to open its shelf as a deck of cards.
- Tap a card to **flip** it from the cover to an overview: summary, status, rating and actions.
- Move between books with **Previous / Next**, by swiping, or with the arrow keys. The toolbar button **shuffles** the deck.
- From a card you can start reading, mark a book finished or not finished, rate it, review it and set the date finished (**Rate, review & date**), add it to a Collection shelf, read it again, or delete it from your books. A finished book's card shows the actual day it was finished. Every button on a card is a pill.

### What to Read
- Picks **three books** from the Want to Read shelf and gives the reason for each one, such as "Waiting the longest" or "A short read".
- A mood picker changes the picks: Anything, Short, Familiar or Surprise.
- **I'll read this** moves the book to Currently Reading. **Save for later** hides it from the picks for 12 hours. Both show a confirmation message at the bottom.
- The top-right button deals three different books.

### Progress
- A **yearly reading goal** ring, showing whether you're ahead of or behind pace. Tap Change Goal to adjust it.
- One card per book you're reading, with a **draggable progress bar** that plays a rising tone as it moves, ±1 page buttons, +25 pages, and Save Page.
- There is no Finished button: take the slider to the last page (or tap +25 to the end) and tap **Finish Book**. It asks for an optional star rating and the date finished (today unless you change it); **Not Yet** puts the bookmark back. Finishing celebrates with confetti and a confetti sound.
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
| Shuffle | Deck toolbar |
| Checklist | Checklist layout on My Books |
| Easy to see progress | Progress tab, collection stats, progress badges on covers |
| Mark as not completed | Untick in the checklist, "Not finished" swipe, "Mark as not finished" on Progress, card back toggle |
| Persistent across launches | Project 1: a JSON file. Project 2: the Supabase database per account, with an offline copy; layout and sound settings in UserDefaults |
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
