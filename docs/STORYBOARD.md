# My Bookshelf, Project 2: Storyboard

The visual storyboard, with 30 drawn iPhone and iPad screens, is in `docs/STORYBOARD.html`. Open it in any web browser (double-click the file in Finder). This page is the map that goes with it: how the screens connect, and which frame to look at.

Frame ids (A1, B3, and so on) match the labels in the HTML file.

## Navigation map

```mermaid
flowchart TD
    Launch[App launch] --> HasSession{Signed in?}
    HasSession -->|No| SignIn[A1 Sign in]
    HasSession -->|Yes| Tabs[Five tabs]
    SignIn -->|Create an account| SignUp[A2 Sign up]
    SignUp -->|Username taken or short password| SignUp
    SignUp -->|Account created| FirstRun{Any books yet?}
    SignIn -->|Signed in| FirstRun
    FirstRun -->|"No, first time"| Choice[A3 First-run choice]
    FirstRun -->|Yes| Tabs
    Choice -->|Start with a sample shelf| Tabs
    Choice -->|Start empty| Tabs

    Tabs --> MyBooks[My Books]
    Tabs --> Choose[H1 What to Read]
    Tabs --> Progress[H2 Progress]
    Tabs --> Friends[E1 Friends]
    Tabs --> Profile[F1 Profile]

    MyBooks --> Queue[B1 Queue]
    MyBooks --> Collection[D1 Collection]
    Queue --> Checklist[B3 Checklist layout]
    Queue --> Select[B4 Select mode]
    Collection --> Select
    Select --> Confirm[B5 Delete confirmation]
    Confirm --> Removed[B6 Books removed]
    Queue --> CoverMenu[B2 Cover menu]
    CoverMenu --> Deck[C1 Card deck]
    Queue --> Deck
    Collection --> Deck
    Collection --> ShelfSheet[D2 New or rename shelf]
    Collection --> ShelfMenu[D3 Reorder and remove]
    Collection --> EmptyColl[D4 Empty Collection]
    Deck --> CardBack[C2 Card back]
    CardBack --> Review[C3 Rating and review]
    CardBack --> AddShelf[C4 Add to shelf]
    AddShelf --> ShelfSheet

    Friends --> Search[E2 Search results]
    Friends --> FriendShelf[E3 Friend shelves, read-only]
    Search --> FriendShelf
    Search --> PrivateView[E5 Private reader]
    PrivateView -->|Send friend request| Search
    FriendShelf --> FriendCard[E4 Friend book card]

    Profile -->|Toggle Public account| Public[F2 Profile, public]
    Profile -->|Sign out| SignedOut[F3 Signed out]
    SignedOut --> SignIn

    Choose -->|"I'll read this"| Progress
```

## Flows at a glance

- **A. Getting in (A1 to A4):** sign in, sign up with a unique username and an 8-character password, the one-time sample-shelf choice, then My Books.
- **B. My Books (B1 to B6):** the Queue in bookcase and checklist layouts, the cover menu, Select, the "Delete 3 books?" confirmation, and the confirming toast.
- **C. A book up close (C1 to C4):** the flip card, rating and review, and Add to shelf.
- **D. Collection (D1 to D4):** your own shelves for finished books. Create, rename, delete, reorder, and the empty state.
- **E. Friends (E1 to E5):** requests, username search, a friend's read-only shelves and book cards, and a private reader who is not yet a friend.
- **F. Profile (F1 to F3):** the private/public toggle and Sign Out.
- **G. iPad (G1, G2):** Friends in two columns, and Collection with larger covers.
- **H. Existing screens (H1, H2):** What to Read and Progress.

## Where each requirement shows up

- **Create:** A2 (account), B1 (add a book with the plus button), A3 (sample shelf), C3 (review), D2 (new shelf), E5 and E2 (friend request).
- **Read:** B1 to B3, D1, E3 and E4, H1, H2.
- **Update:** C3 (rating and review), D2 (rename), D3 (reorder), B1 (move between shelves), F2 (privacy), E1 (accept a request), H2 (reading progress).
- **Delete:** B2 to B6 (delete books, one or many), D3 (remove from shelf), D2 (delete shelf), C3 (clear review), E1 and E2 (decline and cancel).
- **Privacy and sharing:** E3 to E5, F1 and F2.
- **Both devices:** every frame is shown on iPhone, and G1 and G2 show the iPad layouts.

## Notes

- The drawings are wireframes, not final visuals. The real screens use the app's existing warm paper and wood style.
- For the Nov 19 milestone, capture the real prototype screens on an iPhone simulator and an iPad simulator, using this storyboard as the checklist.
