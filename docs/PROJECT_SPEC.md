# My Bookshelf, Project 2: Spec

IS 543, Project 2, Option 2 (own app: full CRUD, hosted). Drafted Nov 11, 2026. Builds on the iOS app submitted for Project 1 (Option B). Companion document: the project plan, which holds the schedule, sources and task list. Status on Dec 1: everything described here is built except the final pass listed at the top of the plan; the plan's "Changes since the first plan" section lists where the build differs from this draft (a plist instead of an xcconfig, manual ordering of Queue shelves and Collection shelves).

## Problem Statement

Readers who own many books struggle in three ways.

1. They cannot decide what to read next. Choosing from a large pile is tiring, so books sit unread.
2. They have no reliable record of what they own, what they are reading, and what they have finished. A notes app or a spreadsheet does not show progress, and it does not stay in step across devices.
3. They have no easy way to organize the books they have read, or to share a reading life with friends. Finished books pile up in one undifferentiated list, there is nowhere to write down what they thought of a book, and a friend cannot see what they have been reading without asking.

The Project 1 app solves the first two on a single phone only. Its collection lives in one file on one device, there are no accounts, nothing is backed up, and nothing can be shared. It also cannot hold a written opinion of a book or group finished books into themed shelves.

## Solution

My Bookshelf becomes a hosted, multi-user app. A reader creates an account, and their books are stored in the cloud, so the collection follows them and survives losing a phone.

- The reader sees their books on three reading shelves (Currently Reading, Want to Read, Finished), called the Queue, as in Project 1.
- A **Collection** view lets them group finished books into shelves they name themselves, such as "Favorites" or "Beach reads", and put those books in any order.
- On any finished book the reader can leave a star rating and a short written review.
- Readers find each other by username and become friends. Each reader chooses whether their shelves are private (visible only to friends) or public (visible to any signed-in reader). Others see them read-only.
- A new reader can start with a sample shelf of 21 recommended books, or start empty.

The app runs on iPhone and iPad. The backend is hosted on Supabase, and the data is protected so a reader can only change their own books, and can only read other people's books when the privacy rules allow it.

## User Stories

### Accounts and first run
1. As a new reader, I want to sign up with an email, a password and a username, so that I have my own bookshelf.
2. As a new reader, I want to be told straight away if my username is already taken, so that I can choose another without losing what I typed.
3. As a new reader, I want to be told if my password is shorter than 8 characters, so that I know why sign-up did not work.
4. As a returning reader, I want to sign in with my email and password, so that I get my books back.
5. As a reader, I want to stay signed in when I close and reopen the app, so that I am not asked to sign in every time.
6. As a reader, I want to sign out, so that nobody who picks up my phone can see or change my shelves.
7. As a reader sharing a phone, I want my previous account's books to be removed from the device when I sign out, so that the next person to sign in does not see them.
7b. As a reader, I want to change my password from my Profile, after confirming my current one, so that I can keep my account secure.
7a. As a reader, I want to permanently delete my account from my Profile, so that my books, reviews, friendships and login are really erased and not just hidden.
8. As a reader, I want a clear message if the username or password is wrong, so that I know what to fix.
9. As a reader, I want my email address never shown to anyone else, so that my contact details stay private.
10. As a reader, I want my password to be stored securely, so that it is safe even if the database is exposed.
11. As a new reader with no books, I want a one-time choice between "Start with a sample shelf (21 books)" and "Start empty", so that I can try the app straight away or build my collection from nothing.
12. As a new reader who chooses the sample shelf, I want all 21 books to appear together, so that I do not wait for them to load one by one.
13. As a reader who chose "Start empty", I want not to be asked again, so that the app does not nag me, even if I later delete every book.

### Queue: seeing and managing what I own
14. As a reader, I want my books grouped on Currently Reading, Want to Read and Finished shelves, so that I can see what I have, what I am reading and what I have finished.
15. As a reader, I want the Queue to be the first thing I see in My Books, so that the most common view is one tap away.
16. As a reader, I want to add a book by searching Open Library, so that its details, summary and cover are filled in for me.
17. As a reader, I want to add a book by typing its title and author, so that I can add books Open Library does not know.
18. As a reader, I want to choose which shelf a new book starts on, so that it lands in the right place.
19. As a reader, I want to move a book between shelves by dragging it or from its menu, so that its status stays accurate.
20. As a reader, I want to record how far I am through a book, so that I can see my progress.
21. As a reader, I want a book to move to Finished when I reach its last page, so that I do not have to update two things.
22. As a reader, I want to mark a book finished or not finished with a tick, so that mistakes are easy to undo.
23. As a reader, I want to switch between a bookcase layout and a checklist layout, so that I can use whichever suits me.
24. As a reader, I want to sort my shelves by my own order, title or author (and my Finished shelf by date finished or rating), so that I can browse my own way.
25. As a reader, I want to flip through a shelf as a deck of cards, so that I can see each book's overview.
26. As a reader, I want help choosing my next book from my Want to Read shelf, so that I am not stuck choosing.
27. As a reader, I want to see my yearly reading goal and my pace, so that I stay motivated.
28. As a reader, I want my changes to be saved to my account straight away, so that they appear on all my devices.
29. As a reader, I want to be told when a change could not be saved, with the change undone, so that I never believe something is saved when it is not.
30. As a reader with no connection, I want the app to open and show my books as of last time, so that I can still look at my shelves.
31. As a reader with no connection, I want a clear message that changes need a connection, so that I know why nothing was saved.

### Collection: organizing what I have read
32. As a reader, I want a switch at the top of My Books between Queue and Collection, so that I can move between reading status and my own organization.
33. As a reader, I want to create a named Collection shelf, so that I can group finished books in my own way.
34. As a reader, I want to rename a Collection shelf, so that I can fix or change its name.
35. As a reader, I want to delete a Collection shelf without losing the books on it, so that tidying up never destroys my library.
36. As a reader, I want to add a finished book to one or more Collection shelves from the book's menu, its card or the checklist, so that I can group it quickly.
37. As a reader, I want to create a new shelf while adding a book to shelves, so that I do not have to leave what I am doing.
38. As a reader, I want a book to appear on several Collection shelves, so that a book can belong to more than one theme.
39. As a reader, I want to drag books into the order I like on a Collection shelf, so that my favorites sit first.
40. As a reader, I want my order to be saved, so that it is the same next time.
41. As a reader, I want a helpful empty state when I have no Collection shelves, so that I know how to start.
42. As a reader, I want Collection shelves to keep a book on them when I re-read it, so that re-reading does not lose my organization.
43. As a reader, I want a book left on its shelves if I untick "finished" by mistake, so that one slip does not scatter my collection.

### Removing books
44. As a reader, I want to delete a book from my books from any shelf, so that I can clean up my collection.
45. As a reader, I want deleting a book to also delete its shelf tags, rating and review, so that nothing stale is left behind.
46. As a reader, I want to remove a book from one Collection shelf without deleting it, so that reorganizing is safe.
47. As a reader, I want a Select button on My Books, so that I can act on several books at once.
48. As a reader, I want to tick several books in both the bookcase and checklist layouts, so that bulk actions work the way I like to browse.
49. As a reader, I want one confirmation that names how many books I am about to delete, so that I do not delete more than I mean to.
50. As a reader, I want to remove several books from a Collection shelf at once, so that tidying a shelf is quick.

### Ratings and reviews
51. As a reader, I want to give a finished book a star rating from 1 to 5, so that I remember how much I liked it.
52. As a reader, I want to write a short review of a finished book, up to 1,000 characters, so that I can record what I thought.
53. As a reader, I want to leave a rating without a review, or a review without a rating, so that I only record what I want to.
54. As a reader, I want to edit my review later, so that my opinion can change.
55. As a reader, I want to clear a review to delete it, so that I can take back what I wrote.
56. As a reader, I want to be unable to rate or review a book I have not finished, so that ratings mean something.
57. As a reader, I want my rating and review kept when I re-read a book, so that my earlier opinion is not lost.
58. As a reader, I want to be told if my review is too long, so that I can shorten it.

### Friends
59. As a reader, I want to search for people by username, so that I can find my friends.
60. As a reader, I want to see whether each search result is already a friend, has a pending request, or is public or private, so that I know what I can do.
61. As a reader, I want to send a friend request, so that I can ask to see a friend's shelves.
62. As a reader, I want to see requests sent to me, so that I can respond to them.
63. As a reader, I want to accept or decline a request, so that I decide who my friends are.
64. As a reader, I want to cancel a request I sent, so that I can take back a mistake.
65. As a reader, I want to be unable to send a request to myself or send the same request twice, so that my friend list stays clean.
66. As a reader, I want a declined request to disappear quietly and be sendable again later, so that nobody is embarrassed.
67. As a reader, I want to see my list of friends, so that I can open their shelves.
68. As a reader, I want to unfriend someone and have it take effect for both of us at once, so that I control who sees my books.

### Privacy and viewing other readers' shelves
69. As a reader, I want my account to start private, so that my books are not shared until I choose.
70. As a reader, I want to switch my account between private and public in my profile, so that I choose who can see my shelves.
71. As a reader with a private account, I want only my friends to see my shelves, so that strangers cannot.
72. As a reader with a public account, I want any signed-in reader to see my shelves, so that I can share my reading widely.
73. As a reader with a private account, I want to still be found by username, so that friends can send me a request.
74. As a reader, I want people who cannot see a private account to see only its username and a "Private" label, so that nothing else leaks.
75. As a reader, I want to open a friend's or a public reader's shelves read-only, so that I can see what they are reading.
76. As a reader viewing someone's shelves, I want to see their Queue and Collection shelves in their order, with cover, title, author and a progress or rating badge, so that I get the full picture.
77. As a reader viewing someone's shelves, I want to see the stars and written review on their finished books, so that I can learn what they thought.
78. As a reader, I want my yearly goal, my statistics and my recommendations kept private from viewers, so that only my shelves are shared.
79. As a reader viewing someone's shelves, I want no edit controls and no way to change anything of theirs, so that browsing is safe.
80. As a reader, I want signed-out visitors to see nothing, so that my shelves are never public to the whole internet.

### Devices and tabs
81. As a reader, I want My Books, What to Read, Progress, Friends and Profile on the bottom tab bar, so that every area is one tap away.
82. As an iPad reader, I want Friends to show my friend list and search on the left and the selected friend's shelf on the right, so that I can use the larger screen.
83. As an iPhone reader, I want Friends to push to a friend's shelf and come back, so that it fits the smaller screen.
84. As a reader, I want the app to work in portrait and landscape on iPhone and iPad, so that it suits how I hold my device.

### Graders and operators
85. As a grader, I want to register my own account against the hosted backend and see my own bookshelf, so that I can check the app end to end.
86. As a grader, I want a README with the deploy URL, how to run locally and which values to fill in, so that I can build the project without guessing.
87. As a grader without credentials, I want a clear "backend not configured" message, so that I know what is missing rather than seeing a crash.
88. As the developer, I want the hosted backend not to pause from inactivity, so that graders can still sign up after the presentation.
89. As the developer, I want real secrets kept out of the repository, so that nothing sensitive is published.

## Implementation Decisions

### Users
- **Reader:** a person who owns books and signs in with an account. Everyone is a reader. There are no administrator, moderator or guest roles.
- **Grader:** a reader who registers a fresh account to review the app, on an iPhone or iPad Simulator.
- **Visitor:** a signed-in reader viewing another reader's shelves read-only. Signed-out visitors can see nothing.

### Entities
- **Account:** owned by the hosted authentication service. It holds the email and a hashed password. Neither is ever shown to other readers or stored by the app.
- **Profile:** one per account. Holds the **username** (unique regardless of upper or lower case, 3 to 20 characters of lowercase letters, digits and underscores, permanent), a **public** flag (starts off, meaning private), and a flag recording that the first-run choice has been made.
- **Book:** belongs to one reader. Holds the fields the Project 1 app already has: title, author, genre, page count, reading status, current page, summary, moods, cover details, and the relevant dates. It also holds a **rating** (1 to 5, optional) and a **review** (text up to 1,000 characters, optional). Book details are not editable after the book is added.
- **Reading status:** one of Currently Reading, Want to Read, Finished. It stays the single source of truth for progress, the yearly goal and recommendations, and is unchanged from Project 1.
- **Collection shelf:** a named shelf belonging to one reader. The name is 1 to 40 characters, unique for that reader. A reader may have at most 20.
- **Shelf membership:** a link between a Collection shelf and a book, with a position. A book may be on many shelves. Shelves are tags, not containers: they have no effect on reading status.
- **Reading goal:** one per reader, with a year and a target of 1 to 500 books. Visible only to its owner.
- **Friendship:** a request from one reader to another, either pending or accepted. There is one record per pair of readers, regardless of who asked, and a reader cannot be friends with themselves.

### CRUD flows
- **Create:** sign up (account and profile), add a book (Open Library search or typed), create a Collection shelf, add a book to a shelf, write a rating or review, send a friend request, choose the sample shelf (creates 21 books in one request).
- **Read:** my shelves (Queue and Collection), a book's card and overview, recommendations, progress, search results, my friends and requests, a friend's or public reader's shelves (read-only).
- **Update:** reading status, current page, rating, review, Collection shelf name, order of books on a shelf, shelf membership, yearly goal, the public/private setting, accepting a friend request.
- **Delete:** a book (with its shelf tags, rating and review), one or several at once; a Collection shelf (books stay); removing a book from a shelf; clearing a review; cancelling, declining or ending a friendship.

### Rules
- **Status changes never alter organization.** Collection shelves, rating and review are never changed or hidden by a change of reading status. This covers re-reading and unticking "finished" by mistake. They change only when the reader edits them, or removes or deletes the book.
- **Writing is gated on Finished.** A book can only be added to a Collection shelf, rated or reviewed while it is Finished.
- **Delete is distinct from remove.** "Delete from my books" removes the book entirely. "Remove from shelf" applies only to Collection shelves and keeps the book.
- **Bulk actions** use one confirmation that names the number of books affected.
- **Ordering:** Queue shelves keep their automatic "most relevant" order and the sort options (the Project 1 shuffle button was removed from My Books). The reader can also arrange any Queue shelf by hand. The Finished shelf starts in order of date finished, which the reader can set, and can be sorted by date finished or rating.
- **First run is final.** A new reader with no books chooses the sample shelf or an empty start once. A flag on the profile means deleting every book never brings the choice back, and there is no way to restore the sample shelf afterwards.
- **Friends:** requests are accepted or declined by the receiver. The sender can cancel. A declined request is removed and can be sent again. Unfriending removes the friendship for both readers at once.
- **Privacy:**
  - Private accounts are findable by username. Non-friends see only the username and a "Private" label.
  - Public accounts' shelves are readable by any signed-in reader.
  - Accepted friends can always read each other's shelves.
  - Signed-out users can read nothing.
  - Visitors never see goals, statistics or recommendations.
- **Search:** by the start of a username, from 2 characters, excluding the searcher, with at most 20 results. Each result shows whether it is a friend, a pending request, public or private.
- **Usernames** are checked for availability before sign-up, with a clear message if taken. The database enforces uniqueness as the final guard, so two simultaneous sign-ups cannot take the same name. The availability check answers only yes or no, and is the one question a signed-out user can ask the server.
- **Saving:** the app needs a connection to make changes. A change is shown immediately, sent to the server, and undone with an error message if it fails. There are no queued offline writes.
- **Offline reading:** a local copy of the reader's shelves lets the app open without a connection. It belongs to one account and is deleted on sign out. The Project 1 local file is ignored and never uploaded.

### Architecture
- The app stays SwiftUI with MVVM. One shared shelf view model remains the single source of truth for the reader's books and Collection shelves. New view models cover the signed-in session and the social features (search, requests, friends, privacy).
- Everything that touches the network sits behind three interfaces: **authentication**, **books and shelves**, and **friends and other readers' shelves**. Each has an in-memory fake used for previews, tests and the frontend-only prototype, and a hosted implementation backed by Supabase.
- The My Books screen gains a Queue / Collection switch. The shelf drawing components are generalized to draw both a status shelf and a Collection shelf. The same components, with actions turned off, draw another reader's shelves.
- The tab bar has five tabs: My Books, What to Read, Progress, Friends, Profile. The sign-in screen replaces the tabs when signed out. On iPad, Friends uses two columns, and every other screen keeps its existing adaptive layout.
- Models used with the Supabase client are marked safe for use off the main actor, and dates are decoded with and without fractional seconds.

### Hosting
- **Platform:** Supabase (Postgres database, authentication, and an auto-generated API). Chosen because the free tier is enough, the API follows directly from the schema, and per-row access rules are built in.
- **Deploy URL:** the Supabase project's address. It is a placeholder in this document until the project is created, and the README will carry the real one.
- **Distribution:** the free Apple developer account cannot distribute to others. Graders unzip the project and run it in Xcode on the iPhone or iPad Simulator. The developer demonstrates on a physical iPhone and a recorded video.
- **Credentials:** the repository and ZIP contain only placeholders. The real project address and publishable key are sent to graders privately. The server-side secret key is never in the app or the repository.
- **Accounts for graders:** email confirmation is turned off in Supabase so anyone can register and sign in at once. The trade-off is that anyone can register with an address they do not own, and this is stated in the README.
- **Availability:** the free plan pauses a project after about 7 days of low activity. A small scheduled job calls the public endpoint once a day to prevent that.

### Schema and access rules
- **Tables:** profiles, books, Collection shelves, shelf memberships, reading goals, friendships. Book and shelf membership records are keyed per reader, because the sample books use fixed identifiers shared by every reader.
- **Constraints** mirror the validation in the app: title 1 to 200 characters, author 1 to 120, page count 1 to 10,000, rating 1 to 5, review up to 1,000 characters, shelf name 1 to 40 and unique per reader, goal 1 to 500.
- **Deleting a book** also deletes its shelf memberships. **Deleting a shelf** deletes only the shelf and its memberships.
- **Row-level security** is on for every table, and is the main protection because the publishable key ships in the app.
  - A reader can create, change and delete only their own books, shelves and memberships.
  - A reader can read a book, shelf or membership if they own it, or the owner is public, or the two are accepted friends.
  - Any signed-in reader can read usernames and the public flag (needed for search and for the "Private" label), and nothing else about a profile.
  - A friendship record is readable by either person. Only the sender can create it, and only as pending. Only the receiver can accept it. Either person can delete it.
  - Reading goals are readable only by their owner.
  - Signed-out users have no access to any table.
- A database trigger creates the profile when an account is created, using the chosen username.

### Prototype milestone (Nov 19)
- The milestone is frontend only: a SwiftUI prototype with navigation into most of the planned screens, running on iPhone and iPad, built against the in-memory fakes with no network. It is submitted as a ZIP plus labeled iPhone and iPad screenshots or a recording.

## Testing Decisions

### What makes a good test
- A good test checks behavior a reader can observe, not how it is built. It sets up a situation, performs an action the way a screen would, and checks what the reader would see or what is stored. It does not depend on private helpers or on the exact order of internal steps, so the code can be reorganized without rewriting tests.

### Seams
The aim is as few seams as possible, as high as possible.

1. **The app's view-model layer, driven against the in-memory fakes.** This is the highest seam inside the app. It covers the book rules (moving between shelves, recording pages, reopening), validation, shelf and tag behavior (create, rename, delete, add, remove, reorder, status changes never altering tags), rating and review rules, bulk delete, the first-run choice, the username-taken message, friend request rules, and what a visitor is allowed to see. Screens are not tested directly.
2. **The database access rules, through a written two-account checklist.** Rules enforced by the database cannot be checked from the app's tests, so this is the second and last seam. The checklist is run by hand against the hosted project before each deadline. It checks that:
   - A stranger cannot read a private reader's books.
   - A friend can.
   - Any signed-in reader can read a public reader's shelves.
   - Unfriending cuts access straight away.
   - Nobody can change or delete another reader's data.
   - A username cannot be taken twice, even in a different case.
   - A signed-out user can read nothing.

### Modules to test
- The Book rules, the draft validation, the shelf and review rules, the friend rules and the visibility rules, all through the view models.
- The hosted implementations are covered by the checklist and a manual end-to-end pass, not by automated tests.

### Prior art
- There are no automated tests in the Project 1 app. The nearest prior art is the in-memory shelf storage and the preview shelf helper, which already let the app run without a file on disk. The new fakes extend that idea.
- Tests use the Swift Testing framework, added as one small test target.

## Out of Scope

- Password reset, email verification, and account deletion.
- Changing a username, or any other profile editing beyond the private/public setting.
- Blocking, one-way following, and notifications outside the app.
- Offline writes. Changes need a connection.
- A web page, or any way to view shelves while signed out.
- Editing a book's title, author, pages, genre, summary or cover. A mistake means deleting and re-adding the book.
- Restoring the sample shelf, or any reset option, after the first-run choice.
- TestFlight or any other distribution to graders' own devices.
- Android and web clients.
- Sharing a single book, commenting on other readers' reviews, and any "add to my shelf" action on someone else's book.

## Further Notes

- **Builds on Project 1.** Project 1 was submitted as a standalone local app. This work adds accounts, hosting, Collection shelves, reviews and friends to the same codebase. The submitted Project 1 is kept separately as a ZIP.
- **Priority order if time runs short:** (1) sign-up and sign-in, book CRUD, hosting and the prototype; (2) ratings, reviews and Collection shelves; (3) friends, search and privacy; (4) drag-to-reorder, bulk delete and the keep-alive job.
- **Key dates:** spec Nov 12; frontend prototype milestone Nov 19; final app and presentation Dec 8.
- **Verified constraints** (Nov 11, 2026): the iOS 27 target needs Xcode 27 on an Apple silicon Mac with macOS 26.6 or later; apps installed with a free Apple account expire after 7 days, so the phone build is reinstalled between Dec 5 and 7; Supabase's built-in email sender only reaches team members at 2 per hour, so email confirmation must be off.
- **Open item:** the deploy URL is a placeholder until the Supabase project exists.
