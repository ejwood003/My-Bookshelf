# My Bookshelf: Project 2

IS 543 Project 2, Option 2 (own app, full CRUD, publicly hosted). My Bookshelf is an iOS app for keeping track of the books you own, and now it has real accounts, a cloud database and friends. It builds on my Project 1 app (a SwiftUI rebuild of my [MyBookshelf web app](https://github.com/ejwood003/MyBookshelf-Project)).

- **Hosted backend (deploy URL):** `https://iicgvnthzxmvxsjsrrlg.supabase.co` (Supabase: Postgres, Auth and row-level security, free plan)
- **App:** SwiftUI, iOS 27 / iPadOS 27, Xcode 27. Open `My Bookshelf Project/My Bookshelf Project.xcodeproj`.
- **Design documents:** [`docs/PROJECT_SPEC.md`](docs/PROJECT_SPEC.md), [`docs/PLAN.md`](docs/PLAN.md), [`docs/ERD.md`](docs/ERD.md), [`docs/STORYBOARD.md`](docs/STORYBOARD.md)

## What it does (CRUD)

| | What the reader can do |
| --- | --- |
| **Create** | Create an account. Add books (search Open Library or type them). Create Collection shelves and add books to them (unfinished books are marked finished first). Rate and review finished books. Send friend requests. |
| **Read** | Shelves, checklist, card deck, What to Read, Progress. Search readers by username. Read a friend's (or a public reader's) shelves, ratings and reviews. |
| **Update** | Move books between shelves, record pages, rate, edit a review, rename and reorder Collection shelves, reorder books on any shelf (drag and drop), set the date a book was finished, sort the Finished shelf by date or rating, change the yearly goal, switch the account between private and public, accept or decline requests. |
| **Delete** | Delete books (one or several at once), delete a Collection shelf (its books stay), unfriend, cancel or decline a request. |

Everything is stored per account on the server. Another reader can see your shelves only if you are friends or your account is public (new accounts are private). The rules are enforced by the database, not the app.

## Running it

The app needs the backend's address and its **publishable** key. These are not in the repository.

1. Open `My Bookshelf Project/My Bookshelf Project.xcodeproj` in Xcode 27. The first build downloads the `supabase-swift` package (File > Packages > Resolve Package Versions if it doesn't).
2. Copy `My Bookshelf Project/My Bookshelf Project/Config/Secrets.example.plist` to `Secrets.plist` in the same folder, and replace the two placeholders:

   | Key | Value |
   | --- | --- |
   | `SUPABASE_URL` | `https://iicgvnthzxmvxsjsrrlg.supabase.co` |
   | `SUPABASE_PUBLISHABLE_KEY` | the `sb_publishable_...` key sent with the submission |

   (If you received the project ZIP, `Secrets.plist` is already filled in.)
3. Choose an iPhone or iPad simulator and press Run.
4. Tap **Create account** and choose any email address (it doesn't have to be real; email confirmation is off), a username and a password of at least 8 characters. Then pick **Start with a sample shelf** to get 21 books, or **Start empty**.

**Without `Secrets.plist`** the app runs in a demo mode with made-up data and no server: nothing is saved, and any sign-in works. This is what the app looked like for the Project 2 milestone.

The publishable key is designed to be shipped in an app; it can only do what the row-level-security rules allow. The secret (`service_role`) key is never used and must never be added.

### Trade-offs, stated plainly
- **Email confirmation is off** so anyone grading can register immediately. The cost is that someone could sign up with an address they don't own. There is no password reset, email verification, account deletion or username change.
- **Changes need a connection.** The last-loaded shelf is kept on the device so the app opens offline (and says so), but edits made offline are refused and undone rather than queued.
- **The free Supabase plan pauses after about 7 days of inactivity.** A GitHub Actions job (`.github/workflows/keep-alive.yml`) asks the database a harmless question once a day to prevent this. If the project is ever paused, restore it from the Supabase dashboard.
- **An app installed from Xcode with a free Apple ID expires after 7 days**, and can't go on TestFlight. To run it, build from Xcode onto a Simulator or a connected phone.

## Setting up the backend from scratch

Only needed to host your own copy.

1. Create a Supabase project. In **Authentication > Providers > Email**, turn **Confirm email** off and set the minimum password length to 8.
2. In the **SQL Editor**, run the files in `supabase/migrations/` in order: `0001_init.sql` (tables, rules, row-level security, functions), `0002_set_shelf_books.sql`, `0003_set_shelf_order.sql`, `0004_book_order.sql`, `0005_delete_account.sql` (lets a reader permanently delete their own account).
3. Put the project's URL and publishable key into `Secrets.plist` (above), and into the GitHub repo settings for the keep-alive job: variable `SUPABASE_URL` and secret `SUPABASE_PUBLISHABLE_KEY`.

## Testing

- **Unit tests** (`My Bookshelf Project/My Bookshelf ProjectTests/`, Swift Testing, 166 tests). Run with Cmd+U in Xcode. They cover the book rules, form validation, backend settings, and the three view models (shelf, friends, session), including that a change the server refuses is undone. They use in-memory stand-ins for the server, so they need no network.
- **Security checks** (`supabase/tests/`). `python3 supabase/tests/security_check.py` creates two throwaway accounts, deletes them at the end, and tries to break every privacy and data rule against the live database (72 checks, ending with the full deletion of both accounts). `supabase/tests/README.md` also has the dashboard settings to confirm and a two-device pass to do by hand.

## How it's built

```
My Bookshelf Project/My Bookshelf Project/
├── MyApp.swift                 Builds the services (real if Secrets.plist exists, demo otherwise)
├── Config/                     Secrets.example.plist (Secrets.plist is gitignored)
├── Models/                     Book, CollectionShelf, Reader, ReadingGoal and their rules
├── Services/
│   ├── AuthService             Protocol, plus SupabaseAuthService and a demo version
│   ├── BookshelfRemote         Protocol for books, shelves and goal, plus SupabaseBookshelfRemote
│   ├── SocialService           Protocol for friends and search, plus SupabaseSocialService and a demo version
│   ├── BookshelfRepository     The per-account offline copy (JSON, encrypted at rest, erased on sign-out)
│   └── AppConfig               Reads and checks Secrets.plist
├── ViewModels/                 @Observable: BookshelfViewModel, SocialViewModel, SessionViewModel, one per screen
├── Views/                      SwiftUI: My Books, Deck, Choose, Progress, Friends, Profile, sign-in
supabase/
├── migrations/                 The whole database as SQL: tables, checks, triggers, policies, functions
└── tests/                      The security checklist and script
```

- **One source of truth.** `BookshelfViewModel` holds the reader's books; every tab reads from it. Screens never talk to the network.
- **Optimistic updates.** A change shows immediately and is sent to the server in order. If the server refuses it, the shelf goes back to the last version the server confirmed and a message explains why.
- **Protocols at the edge.** Because the view models only know the protocols, the same screens run against the real server, the demo data and the unit tests' fakes.
- **Rules live in the database.** Column checks, unique usernames (ignoring capitals), the finished-books-only rule for ratings and shelves, and row-level security are SQL, so a modified or buggy app still can't break them.

### Project 1 features (unchanged)
Wooden bookcase, card deck with a 3D flip, checklist layout, What to Read recommendations, Progress with a yearly goal, drag and drop between shelves, Open Library search, sounds, confetti and haptics. See the app's own [README](My%20Bookshelf%20Project/My%20Bookshelf%20Project/README.md) for those.

## Credits

- Book data, summaries and covers: [Open Library](https://openlibrary.org).
- Backend: [Supabase](https://supabase.com) and the [`supabase-swift`](https://github.com/supabase/supabase-swift) package.
- Page-turn sound: `freesound_community-pageturn-102978.mp3`. The other sounds and the bookcase wood grain are generated in code.
