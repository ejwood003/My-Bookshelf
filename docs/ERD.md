# My Bookshelf, Project 2: Entity Relationship Diagram

The data design for the hosted Supabase (Postgres) database. It matches `docs/PROJECT_SPEC.md` and `docs/PLAN.md`. The diagram source is also saved on its own as `docs/erd.mmd`.

```mermaid
erDiagram
    AUTH_USERS {
        uuid id PK "Managed by Supabase Auth"
        text email "Never shown to other users"
        text encrypted_password "bcrypt hash, managed by Supabase"
        jsonb raw_user_meta_data "Carries the chosen username at sign-up"
    }

    PROFILES {
        uuid user_id PK, FK "References auth.users.id"
        text username UK "3-20 chars, unique ignoring case, permanent"
        boolean is_public "Default false (private)"
        boolean first_run_done "Default false, set once the sample-shelf choice is made"
        timestamptz created_at
    }

    BOOKS {
        uuid user_id PK, FK "References profiles.user_id, cascade delete"
        text id PK "Per-reader id, e.g. hobbit for seed books"
        text title "1-200 chars"
        text author "1-120 chars"
        text genre
        int page_count "1-10000"
        text status "currentlyReading, wantToRead or finished"
        int current_page
        text blurb "Up to 500 chars"
        text_array moods
        text cover_palette
        text cover_image_url "Optional"
        timestamptz date_added
        timestamptz date_started "Optional"
        timestamptz date_finished "Optional"
        int rating "Optional, 1-5, only set while finished"
        text review "Optional, up to 1000 chars"
        timestamptz review_updated_at "Optional"
        timestamptz last_skipped_at "Optional"
        int page_before_finishing "Optional"
    }

    COLLECTION_SHELVES {
        uuid id PK
        uuid user_id FK "References profiles.user_id, cascade delete"
        text name "1-40 chars, unique per reader"
        int position "Order of the shelf in Collection"
        timestamptz created_at
    }

    SHELF_BOOKS {
        uuid shelf_id PK, FK "References collection_shelves.id, cascade delete"
        text book_id PK, FK "With user_id references books, cascade delete"
        uuid user_id FK "Same reader as the shelf and the book"
        int position "Saved manual order within the shelf"
    }

    READING_GOALS {
        uuid user_id PK, FK "References profiles.user_id, cascade delete"
        int year
        int target_books "1-500"
    }

    FRIENDSHIPS {
        uuid id PK
        uuid requester_id FK "References profiles.user_id"
        uuid addressee_id FK "References profiles.user_id"
        text status "pending or accepted"
        timestamptz created_at
    }

    AUTH_USERS ||--|| PROFILES : "has one"
    PROFILES ||--o{ BOOKS : "owns"
    PROFILES ||--o{ COLLECTION_SHELVES : "owns"
    PROFILES ||--o| READING_GOALS : "sets one"
    COLLECTION_SHELVES ||--o{ SHELF_BOOKS : "contains"
    BOOKS ||--o{ SHELF_BOOKS : "is tagged on"
    PROFILES ||--o{ FRIENDSHIPS : "sends as requester"
    PROFILES ||--o{ FRIENDSHIPS : "receives as addressee"
```

## How to read it

- `||--o{` means one to many, `||--||` means exactly one to exactly one, and `||--o|` means one to zero-or-one.
- `PK` is a primary key, `FK` a foreign key and `UK` a unique key. A table with two `PK` rows has a composite primary key.
- `AUTH_USERS` is Supabase's own table. It is shown for context and is not created by our migration.

## Tables

- **AUTH_USERS:** holds the sign-in email and the hashed password. The app never stores or sees a password, and other readers can never read this table.
- **PROFILES:** one per account. The username is how friends find each other. `is_public` decides whether non-friends can read the reader's shelves. `first_run_done` records that the sample-shelf choice was made, so it is never offered again. A database trigger creates the row when the account is created.
- **BOOKS:** one row per book per reader. The primary key is `(user_id, id)` because the 21 sample books use fixed ids (such as `hobbit`) that every reader shares, and those ids select the bundled covers. `rating` and `review` live on the book, so deleting the book deletes both.
- **COLLECTION_SHELVES:** the reader's named Collection shelves.
- **SHELF_BOOKS:** the tags. It joins a shelf to a book, and `position` stores the reader's drag-to-reorder. A book can be on many shelves, and a shelf can hold many books.
- **READING_GOALS:** one yearly goal per reader. It is readable only by its owner.
- **FRIENDSHIPS:** a friend request, `pending` until the addressee accepts it and `accepted` afterwards. Declining, cancelling and unfriending all delete the row.

## Constraints that the diagram cannot show

- **Usernames:** unique ignoring upper and lower case, 3 to 20 characters of lowercase letters, digits and underscores. They cannot be changed after sign-up.
- **Books:** `status` is one of `currentlyReading`, `wantToRead`, `finished`. `rating` is 1 to 5, `review` is at most 1,000 characters, `page_count` is 1 to 10,000, and title and author are limited to 200 and 120 characters.
- **Shelves:** a name is unique for each reader, a reader may have at most 20 shelves, and `shelf_books` may only join a shelf and a book that belong to the same reader.
- **Friendships:** `requester_id` and `addressee_id` must differ, and there is at most one row per pair of readers whichever direction the request went. Only the requester can create a row (as `pending`), only the addressee can change it to `accepted`, and either can delete it.
- **Deleting:** deleting a profile cascades to its books, shelves, goal and friendships. Deleting a book removes its `shelf_books` rows. Deleting a shelf removes only its `shelf_books` rows, never the books.

## Who can read what (row-level security)

- **Owner:** reads and writes all of their own rows.
- **Friend:** reads another reader's books, shelves and `shelf_books` when an accepted friendship exists. Never writes.
- **Any signed-in reader:** reads another reader's books, shelves and `shelf_books` when that reader's `is_public` is true. Reads every profile's `username` and `is_public` (for search and the "Private" label).
- **Signed-out visitor:** reads nothing.
- **Never shared:** `READING_GOALS` is owner-only, and `AUTH_USERS` (email and password hash) is never exposed to other readers.
