# Security checklist

The backend's rules (who can see and change what) live in the database, not in the app, so they are tested against the real database. Run this before every deadline and after every change to `supabase/migrations/`.

## 1. Automatic check (about 10 seconds)

```
python3 supabase/tests/security_check.py
```

It reads the address and publishable key from `Secrets.plist` (or the `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` environment variables), creates two throwaway accounts through the public API, and tries to break each rule below. It prints `PASS` or `FAIL` for every check and exits with an error if any fail. It uses only the publishable key, so it can do nothing the app itself couldn't.

Last full run: 58 of 58 checks passed. Account deletion added 14 more (72 in total); run `supabase/migrations/0005_delete_account.sql` in the SQL editor first, then run the script again to confirm all 72 pass.

The two throwaway accounts are named `qa_<tag>_a` and `qa_<tag>_b`. The run ends by deleting both through the same account-deletion function the app uses, so nothing is left behind. (Accounts left by older runs, before deletion existed, can be removed in the dashboard under **Authentication > Users**.)

| # | Rule | Checked |
| --- | --- | --- |
| 1 | A private account's books, shelves, shelf contents and goal cannot be read by strangers | yes |
| 2 | A stranger can still find the username in a search (so they can send a request) | yes |
| 3 | A friend can read books, ratings, reviews and shelves, but not the goal | yes |
| 4 | A pending request opens nothing | yes |
| 5 | Unfriending cuts access immediately | yes |
| 6 | Going public lets any signed-in reader look, and going private closes it again | yes |
| 7 | Signed-out visitors can read nothing, and can't search | yes |
| 8 | Nobody can change or delete someone else's books, privacy or shelves, friends included | yes |
| 9 | Usernames are unique even with different capitals, are stored lowercase, can't contain spaces or symbols, and can't be changed | yes |
| 10 | Emails are unique, and passwords under 8 characters are refused | yes |
| 11 | Nobody can befriend themselves, send a request as someone else, send an already-accepted request, or send a second request for the same pair | yes |
| 12 | Only the person asked can accept a request | yes |
| 13 | Rules on data: a rating or shelf only for finished books, a page within the book, a review of up to 1,000 characters, a goal of up to 500 books, shelf names unique regardless of capitals | yes |
| 14 | Deleting a book removes it from every shelf, and deleting a shelf keeps its books | yes |
| 15 | Deleting an account is a full delete: the login stops working, and its books, shelves, profile and friend requests are gone, the username is free again, other accounts are untouched, and a signed-out visitor can't call it | yes (needs migration 0005) |

## 2. Dashboard settings (check by eye, once)

These can't be tested from outside, so look at them in the Supabase dashboard:

- [ ] **Authentication > Providers > Email > Confirm email** is **off** (graders can register with any address).
- [ ] **Authentication > Providers > Email > Minimum password length** is **8**. The app already checks this, but the server should too.
- [ ] **Table Editor**: every table in `public` shows **RLS enabled**.
- [ ] No secret key (`sb_secret_...` or `service_role`) is in the repo, the app, or the ZIP: `rg "sb_secret_|service_role" .` finds nothing.
- [ ] `Secrets.plist` is not in the repo (it is in `.gitignore`).

## 3. Two-device pass in the app (about 5 minutes)

Use two simulators (or a simulator and the phone), signed in as two different accounts, A and B.

1. A creates an account, picks **Start with a sample shelf**, rates a finished book, writes a review, and makes a Collection shelf. Quit and relaunch: it is all still there.
2. Sign in as A on the second simulator: the same books, shelves and order appear.
3. B searches for A. A is private: B sees "Private" and can't open the shelves.
4. B sends a request. A sees it (pull to refresh, or switch tabs) and accepts. B can now open A's shelves, read-only, with no edit controls.
5. A reorders a Queue shelf and a Collection shelf. B pulls to refresh and sees A's new order.
6. A unfriends B. B can no longer open A's shelves.
7. A switches to **Public**. B can open A's shelves without being a friend. A switches back to **Private**.
8. Turn on Airplane Mode and change a page number: an error appears and the page goes back. Turn it off and change it again: it saves.
9. Sign out: the shelves disappear. Sign in again: they come back.
10. Profile > Change password: a wrong current password is refused, a new password under 8 characters or equal to the old one is refused, and a good change works. Sign out and sign in with the new password (the old one no longer works).
11. On a spare account, open Profile > Delete account, enter a wrong password (it is refused and nothing is lost), then the right one. The app returns to sign-in, signing in with that email fails, and the account is gone from **Authentication > Users** and from the `profiles` table.
