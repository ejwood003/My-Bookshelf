# My Bookshelf, Project 2: Plan

Last updated: Dec 1, 2026

> **Status (Dec 1):** the backend, accounts, cloud books and shelves, friends, ordering and tests are built and working. What remains is the final pass: README (done), demo video, reinstalling on the iPhone on Dec 5 to 7, and the final ZIP. Sections 4 to 6 describe the design as it was built, with the changes listed under "Changes since the first plan" at the end of section 6.

Project 2 (Option 2: own app, full CRUD, hosted) builds on the submitted Project 1 iOS app. This plan reflects the design agreed in the planning conversation. The project spec (`docs/PROJECT_SPEC.md`) is written from it.

## 1. Summary

Keep the existing SwiftUI app and add:
- Accounts (sign up, sign in, sign out) with a unique username.
- A hosted Supabase backend (Postgres, Auth, row-level security) that stores each reader's books.
- A **Queue / Collection** switch on My Books. Queue is the three reading-status shelves. Collection is the reader's own named shelves for finished books.
- A star rating and a written review on finished books.
- Friends (request, accept, unfriend), username search, and a private/public account setting, with a read-only view of a friend's or public user's shelves.
- A one-time choice for a new account: start with the 21 sample books, or start empty.

Platform: SwiftUI, iOS 27.0 deployment target, iPhone and iPad. Backend: Supabase free tier.

## 2. Where the project stands (Project 1 baseline)

- **Create:** Add Book sheet with Open Library search.
- **Read:** shelves, checklist, card deck, What to Read, Progress.
- **Update:** status, page, rating, yearly goal. No review text.
- **Delete:** one book at a time (added after Project 1 was submitted), with a confirmation and a toast.
- **Persistence:** a single local JSON file, `bookshelf-v1.json`, in Application Support. No accounts, no cloud.
- **Key rule:** a book's shelf is its `ReadingStatus` (`currentlyReading`, `wantToRead`, `finished`). Progress, the yearly goal and recommendations all depend on it, so it stays unchanged.
- **Tabs today:** My Books, What to Read, Progress.
- The `MyBooks` code, `BookshelfViewModel` and `Book` rules are reused. Project 1's submitted ZIP is kept separately.
- The project folder is not a git repo yet.

## 3. Final design

### Accounts
- Sign up with email, password (minimum 8 characters) and a username. Sign in. Sign out. Change password (Profile; asks for the current password first). Delete account (Profile; asks for the password, then permanently erases the login and everything under it).
- Passwords are hashed by Supabase Auth (bcrypt, in its own `auth.users` table). The app never stores or sees a password.
- Username: 3 to 20 characters (lowercase letters, digits, underscore), unique regardless of upper or lower case, permanent.
- If a username is already taken, the sign-up form shows "That username is already taken". An availability check runs before sign-up. A database unique rule is the real guard, so two people signing up at once cannot both get it.
- Email is never shown to other users.
- "Confirm email" is turned off in Supabase, so graders can register with any address and get in immediately. Trade-off: anyone can register with an address they don't own. Acceptable for a course project and stated in the README.
- Out of scope: password reset, email verification, account deletion, username changes.

### First run
- A brand-new account with no books sees a one-time choice: **Start with a sample shelf (21 books)** or **Start empty**.
- The choice is final. A flag on the profile records that it was made, so deleting every book never shows it again.
- The 21 books are the existing seed books with their bundled covers, inserted in one batch request.
- There is no "Restore sample shelf" menu item. The old one is removed.

### My Books: Queue and Collection
- A switch at the top of My Books toggles **Queue** and **Collection**. Queue shows first.
- **Queue:** the three status shelves exactly as today (bookcase or checklist layout, "most relevant" order, sort and shuffle menu).
- **Collection:** the reader's own named shelves, shown in the same bookcase style.
  - Create, rename and delete shelves. Names are 1 to 40 characters and unique per reader. At most 20 shelves.
  - Deleting a shelf deletes only the shelf, never the books on it.
  - Shelves are tags. A book can be on several shelves, and a book's reading status is not affected by its shelves.
  - Only finished books can be added to a shelf. This is done with **Add to shelf...** (long-press menu, card back, or checklist swipe), where the reader ticks shelves or creates a new one.
  - Drag to reorder books inside a shelf. The order is saved.
  - If the reader has no shelves yet, Collection shows an empty state with a Create Shelf button.

### Removing books
- **Delete from my books:** available on any shelf. Removes the book, its shelf tags, rating and review.
- **Remove from shelf:** available on Collection shelves. The book stays in My Books, still Finished.
- **Select:** a button on My Books lets the reader tick several books (bookcase and checklist layouts) and then delete them, or remove them from the shelf. One confirmation names the count, for example "Delete 4 books?".

### Ratings and reviews (the Update flow)
- Book details (title, author, pages, genre, summary, cover) are not editable. A typo means deleting the book and adding it again.
- Star rating 1 to 5, and one written review per book (up to 1,000 characters). A rating and a review are independent.
- Both can only be written while the book is Finished. The reader can edit a review, or clear it to delete it.
- Collection shelves, rating and review are never changed or hidden by a status change. This applies to re-reading ("Read it again") and to "Mark as not finished" by mistake. They change only when the reader edits them, or removes or deletes the book.
- Other existing Update flows stay: move between shelves, record a page, change the yearly goal.

### Friends and privacy
- The reader finds people by username (search starts at 2 characters, matches the start of a username, excludes themselves, shows at most 20 results). Each result shows its state: Friend, Pending, Public or Private.
- **Requests:** the reader sends a request. The other person accepts or declines.
  - No friending yourself, no duplicate requests.
  - The sender can cancel a pending request.
  - A declined request simply disappears with no notice, and can be sent again.
  - Unfriending ends the friendship for both people immediately.
  - No one-way follows, no blocking, no notifications outside the app.
- **Privacy:** new accounts start private. The toggle is on the Profile screen.
  - Private: non-friends see only the username and a "Private" label.
  - Public: any signed-in user can view the shelves read-only. Nothing is readable when signed out.
  - Accepted friends can always view the shelves read-only.
- **What a viewer sees:** Queue and Collection shelves in the owner's order, each book's cover, title and author, the progress or rating badge, and the stars and written review on finished books. A viewer never sees the yearly goal, stats or recommendations, and has no edit controls or "add to my shelf" button.

### Navigation and devices
- Five tabs on the bottom bar: **My Books, What to Read, Progress, Friends, Profile**.
- Signed-out users see the sign-in screen instead of the tabs.
- Friends: on iPad, a two-column layout (friend list and search on the left, the selected person's read-only shelf on the right). On iPhone, normal push navigation.
- Profile: the private/public toggle, the username, Change password, Sign Out, and Delete account.
- Everything else uses the existing adaptive layouts (size classes). iPad keeps the system's default tab bar behaviour.

## 4. Data model

```mermaid
erDiagram
    AUTH_USERS ||--|| PROFILES : has
    PROFILES ||--o{ BOOKS : owns
    PROFILES ||--o{ COLLECTION_SHELVES : owns
    COLLECTION_SHELVES ||--o{ SHELF_BOOKS : contains
    BOOKS ||--o{ SHELF_BOOKS : "tagged on"
    PROFILES ||--o| READING_GOALS : sets
    PROFILES ||--o{ FRIENDSHIPS : "requests or receives"
```

- **`profiles`:** `user_id` (primary key, matches the Auth user), `username` (unique on lower case), `is_public` (default false), `first_run_done` (default false). Created by a database trigger when the Auth user is created, using the username sent at sign-up.
- **`books`:** primary key `(user_id, id)`. The id is text because the seed books use fixed ids such as `hobbit`, which drive bundled covers. Columns mirror `Book` in snake_case, plus `review` (text, up to 1,000 characters) and `review_updated_at`. Checks mirror the existing validation: title 1 to 200, author 1 to 120, page_count 1 to 10000, rating 1 to 5, status in the three values.
- **`collection_shelves`:** `id`, `user_id`, `name` (1 to 40, unique per user), `position`.
- **`shelf_books`:** `(shelf_id, user_id, book_id)`, `position`. Deleting a shelf or a book cascades to its rows here.
- **`reading_goals`:** `user_id` (primary key), `year`, `target_books` (1 to 500). Readable only by its owner.
- **`friendships`:** `requester_id`, `addressee_id`, `status` (`pending` or `accepted`), `created_at`. One row per pair (unique regardless of direction), and requester and addressee must differ.

### Row-level security (every table)
- A helper function `can_view(owner)` is true when the owner is the signed-in user, or the owner's profile is public, or an accepted friendship exists between the two.
- `books`, `collection_shelves`, `shelf_books`: select requires `can_view(user_id)`. Insert, update and delete require `user_id = auth.uid()`.
- `profiles`: any signed-in user can read `username` and `is_public` (needed to search and to show "Private"). Only the owner can update their own `is_public` and `first_run_done`. The username can't be changed.
- `friendships`: either party can read the row. Only the requester can insert it, and only as `pending`. Only the addressee can change it to `accepted`. Either party can delete it (cancel, decline or unfriend).
- `reading_goals`: owner only.
- `username_available(text)`: a function that returns only yes or no, and the one thing a signed-out user can ask the server.
- The signed-out (`anon`) role has no table access beyond that function.

## 5. App architecture

The design keeps `BookshelfViewModel` as the one place every screen reads from, and puts everything that touches the network behind protocols, so the screens can be built and tested without a backend.

```mermaid
flowchart LR
    Views --> ViewModels
    ViewModels --> BookshelfViewModel
    ViewModels --> SocialViewModel
    ViewModels --> SessionViewModel
    BookshelfViewModel --> BookshelfRemote
    SocialViewModel --> SocialService
    SessionViewModel --> AuthService
    BookshelfRemote --> FakeStores
    SocialService --> FakeStores
    AuthService --> FakeStores
    BookshelfRemote --> SupabaseStores
    SocialService --> SupabaseStores
    AuthService --> SupabaseStores
    SupabaseStores -->|"HTTPS + JWT"| Supabase
    Supabase --> Postgres
```

- **Protocols:** `AuthService`, `BookshelfRemote` (books, shelves, shelf membership and order, goal), `SocialService` (search, requests, friends, other people's shelves).
- **Two implementations of each:** fake in-memory ones (for the Nov 19 prototype, previews and tests) and Supabase ones (after the milestone).
- **`BookshelfViewModel`:** keeps its API. Changes are applied locally first, then pushed to the store. If a push fails, the change is rolled back and `saveError` is shown. The app needs a connection to make changes.
- **New view models:** `SessionViewModel` (sign-in state, first-run choice), `SocialViewModel` (search, requests, friends, privacy), plus view-model state for the Queue/Collection switch and multi-select in `MyBooksViewModel`.
- **Shelves in the UI:** `ShelfSection` is currently keyed by `ReadingStatus`. It becomes keyed by "a status shelf or a Collection shelf", so `BookcaseView` and `ShelfSectionView` can draw both. `ReadingStatus` itself is not changed.
- **New views:** sign-in/sign-up, first-run choice, shelf management (create, rename, delete, Add to shelf), review editor, Friends (search, requests, friend list, read-only shelf viewer), Profile.
- **Read-only shelf viewer:** reuses the shelf drawing views with all actions switched off.
- **Swift settings:** the target uses `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` in Swift 5 mode. Data models used with the Supabase client must be marked `nonisolated` (a known issue with this setting), to keep the build warning-free.
- **Dates:** the Supabase decoder must accept timestamps with and without fractional seconds.
- **Offline cache:** the existing JSON file becomes a read-only cache so the app opens offline. It is named per account and deleted on sign out. `bookshelf-v1.json` from Project 1 is ignored and never uploaded.
- **Dependency:** `supabase-swift` (v2.x, pinned at 2.55.8, needs Xcode 16.4 or later), added with Swift Package Manager. Use the publishable key, never the secret key.

## 6. Hosting, config and secrets

- **Platform:** Supabase (free tier). The deploy URL is `https://<project-ref>.supabase.co`.
- **Config:** `Config/Secrets.example.plist` holds placeholders for `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. The real `Secrets.plist` is gitignored and is not in the repo. (A plist replaced the planned xcconfig because a URL's `//` starts a comment in an xcconfig.)
- **Graders:** the real values are sent to graders privately, or the ZIP includes the filled-in `Secrets.plist`. Without the file the app runs in a demo mode with made-up data and no server, instead of a "Backend not configured" screen.
- **Never commit** the secret (`service_role`) key.
- **Database:** the schema, functions and policies live in `supabase/migrations/` in the repo.
- **Keep-alive:** free Supabase projects pause after about 7 days of low activity. A small scheduled GitHub Actions job calls the public REST endpoint once a day with the publishable key. It is documented in the README.
- **README must include:** deploy URL, how to run locally, which values graders need (placeholders), the email-confirmation trade-off, and Simulator run steps.
- **Git:** the `.gitignore` covers `Secrets.plist`, `xcuserdata` and `.DS_Store`. Project 1 is already saved as a separate ZIP, so no baseline tag is needed.

### Changes since the first plan
- **Queue shelves can be put in a manual order** (drag and drop, or a Reorder sheet). The order is saved in a nullable `books.position` column, and the Progress screen follows it. A book that changes shelf loses its place (a database trigger clears `position`), and books without a place follow the placed ones in the old "most relevant" order. The sort menu's "Most relevant" is now labelled "My order".
- **Collection shelves can be reordered** (move up and down, or the Reorder sheet), stored in `collection_shelves.position`.
- **Database functions for ordered writes:** `set_shelf_books`, `set_shelf_order` and `set_book_order` (migrations 0002 to 0004) rewrite an order in one request, running with the caller's rights so row-level security still applies. `delete_my_account` (0005) is the one function that runs with elevated rights: it takes no argument and deletes only `auth.uid()`'s row in `auth.users`, and every table cascades from there, so the delete is complete (no soft-delete flag).
- **Reads always name the owner** (`user_id = ...`), because public accounts' rows are readable by anyone signed in.
- **Insert and update are separate requests**, because the guard triggers on `books` run on every insert, including the insert half of an upsert.
- **Failures:** each change is sent in order; if one is refused, it and everything queued behind it is undone, and the shelf returns to the last version the server confirmed.

## 7. Schedule

*(The schedule below is the original plan, kept as written. See the status note at the top.)*

### Now to Nov 12: spec and setup
- Write `docs/PROJECT_SPEC.md` (due Nov 12): problem, users, entities, CRUD flows, hosting choice, out of scope, "builds on Project 1".
- Install Xcode 27 (free; needs an Apple silicon Mac on macOS 26.6 or later, which this Mac is) and confirm Project 1 builds. This is needed for iPad Simulator screenshots.
- Set a real bundle identifier. The current one is a `devplaceholder...` value.
- Confirm the iPhone is on iOS 27 or later (confirmed by the author).

### Nov 12 to Nov 19: frontend prototype (milestone)
The milestone is frontend only. No backend or full CRUD is required. It must show navigation into most of the main UI areas and build and run on iPhone and iPad.

Build, against fake in-memory data behind the protocols:
- Sign in and sign up (including the taken-username error).
- The first-run choice.
- My Books with the Queue / Collection switch, shelf create, rename, delete and reorder, Add to shelf, and Select.
- The card deck with rating and review.
- Friends: search, requests, friend list, and a friend's read-only shelf (two-column on iPad).
- Profile: privacy toggle and Sign Out.
- What to Read and Progress (existing).

Submit by Nov 19: a ZIP of the Xcode project (everything needed to open and run it) and a PDF and/or Loom video with labeled iPhone and iPad screenshots or screen recordings.

Screenshot checklist (capture each on an iPhone simulator and an iPad simulator, in portrait, and landscape where it differs):
1. Sign in and sign up, including the "username taken" error.
2. First-run choice.
3. My Books, Queue, bookcase layout.
4. My Books, Queue, checklist layout.
5. My Books, Collection (with a few shelves), and the create/rename shelf sheet.
6. Select mode with several books ticked, and the "Delete 4 books?" confirmation.
7. A card back with rating, the review editor, and Add to shelf.
8. Friends: search results, pending requests, friend list.
9. A friend's read-only shelf (iPad shows the two-column layout).
10. Profile with the privacy toggle.
11. What to Read and Progress.

### Nov 20 to Dec 1: backend
1. Create the Supabase project. Apply the migration (tables, constraints, functions, row-level security).
2. Real `AuthService` and sign-up, including the username trigger and availability check.
3. Real `BookStore` for books, shelves and goal. Batch-insert the 21 sample books.
4. Reviews and Collection shelves stored in the cloud.
5. Real `FriendStore`: search, requests, friends, read-only shelves.
6. Per-account offline cache.
7. The daily keep-alive job.

### Dec 1 to Dec 8: finish
- Run the security checklist and unit tests. Fix issues.
- Write the README. Record the demo video.
- Reinstall the app on the iPhone on Dec 5 to 7 so the free-account 7-day limit does not expire it on presentation day.
- Final ZIP and presentation on Dec 8.

## 8. Testing

- **Swift Testing target (built, 166 tests):** book rules (move, record page, reopen), draft validation, sign-up rules, backend settings, review length, friend-visibility logic, shelf and queue ordering, optimistic updates and rollback, the first-run choice, and sign-out. It runs against in-memory fakes of the three protocols.
- **Security checklist (built):** `supabase/tests/README.md` plus `supabase/tests/security_check.py`, which runs 72 checks with two throwaway accounts (deleted at the end) against the live database (the first 58 pass; the 14 for account deletion need migration 0005 run first). Run before each deadline. It checks that:
  - A private user cannot be read by strangers.
  - A friend can read.
  - Unfriending cuts access.
  - Nobody can write to someone else's data.
  - Usernames cannot be duplicated, even with different capitalization.
- **Manual end-to-end pass** against the live backend: create, edit (rating and review), delete a book; sign in on a second simulator and confirm the data matches; confirm a failed save shows an error and rolls back.
- **Devices:** run on an iPhone simulator, an iPad simulator and the physical iPhone.

## 9. Cut line

If time runs short by Dec 1, cut from the bottom of this list first:
1. Sign-up and sign-in, books CRUD, hosting, and the Nov 19 prototype.
2. Ratings, reviews and Collection shelves.
3. Friends, search and the private/public setting.
4. Drag-to-reorder, multi-select delete, and the daily keep-alive job.

## 10. Verified facts and risks

Researched on Nov 11, 2026 (primary sources: Supabase docs, the `supabase-swift` repo, Apple developer pages).
- **Xcode:** an iOS 27.0 target needs Xcode 27 or later. It requires macOS Tahoe 26.6 or later and an Apple silicon Mac. Latest was 27.2 (Oct 29, 2026). The download size was not found on an Apple page.
- **iPhone:** the phone must run iOS 27 or later.
- **Free Apple ID:** apps installed from Xcode expire after 7 days and must be reinstalled. TestFlight and ad hoc sharing are not possible without the paid program, so graders run the app from Xcode in the Simulator.
- **Supabase free plan:** projects pause after about 7 days of low activity, and a paused project can be restored (up to 1 year). Two free projects per account.
- **Supabase Auth:** "Confirm email" is on by default. The built-in email sender only sends to your own team's addresses, at 2 emails per hour, so confirmation must be off for graders to register.
- **Keys:** the publishable key (formerly `anon`) is safe to ship in an app when row-level security is on. The secret key (formerly `service_role`) bypasses security and must never be in the app.
- **`supabase-swift`:** v2.55.6, needs Xcode 16.4+ and Swift 6.1+. A known issue with default MainActor isolation means models must be marked `nonisolated`. Building in Swift 5 mode with zero warnings is not confirmed by a primary source, so it needs to be checked in Xcode.

Risks:
- Nothing has been built or run yet, because Xcode is not installed.
- The scope (friends, privacy, Collection shelves, reviews) is large for the time. The cut line in section 9 is the safety valve.
- Row-level security mistakes would expose private shelves. The security checklist guards this.
- Graders must receive the Supabase URL and publishable key privately. Without them the final app only shows the "Backend not configured" screen, so send them with the submission.

## 11. Out of scope

Password reset, email verification, account deletion, username changes, blocking, one-way follows, notifications outside the app, offline writes (changes need a connection), a public web page or signed-out viewing, editing book details (title, author, pages, genre, summary, cover), a "Restore sample shelf" or reset option, TestFlight, Android or web clients.

## 12. Task list

- [x] Write `docs/PROJECT_SPEC.md` (due Nov 12)
- [x] Install Xcode 27, set a real bundle identifier, confirm the app builds
- [ ] Put the whole project (app, `supabase/`, `docs/`, `.github/`) in one git repo and push it to GitHub
- [x] Build the fake stores and the `AuthService`, `BookshelfRemote` and `SocialService` protocols
- [x] Prototype: sign-in and sign-up, first-run choice
- [x] Prototype: Queue / Collection, shelf management, Add to shelf, Select
- [x] Prototype: rating and review, Friends, Profile, five-tab navigation
- [x] Check every prototype screen on iPhone and iPad, capture the screenshot checklist (Nov 19)
- [x] Submit the milestone ZIP and the labeled PDF or Loom (Nov 19)
- [x] Create the Supabase project and apply the migration
- [x] Real `AuthService` with username availability and trigger
- [x] Real `BookshelfRemote`, batch sample-shelf insert, per-account cache
- [x] Real `SocialService`, privacy toggle, read-only shelves
- [ ] Daily keep-alive GitHub Actions job: written and tested by hand; turns on once the repo is on GitHub and the variable and secret are added
- [x] `supabase/tests/` security checklist and script (58 of 58 pass)
- [ ] Swift Testing target: 166 tests written and passing outside Xcode; add the unit test target in Xcode and run Cmd+U
- [x] README: deploy URL, run locally, placeholders, Simulator steps, trade-offs
- [ ] Demo video, reinstall on iPhone (Dec 5 to 7), final ZIP (Dec 8)
