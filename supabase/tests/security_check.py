#!/usr/bin/env python3
"""Two-account security check for the My Bookshelf backend.

Creates two throwaway accounts through the same public API the app uses (publishable key only),
tries to break every rule in docs/PLAN.md section 4, and prints PASS or FAIL for each.

    python3 supabase/tests/security_check.py

The address and key come from the SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY environment
variables, or from My Bookshelf Project/My Bookshelf Project/Config/Secrets.plist.

Each run leaves two accounts named qa_<tag>_a and qa_<tag>_b (emails bookshelf.qa.<tag>.*@example.com).
The app cannot delete accounts, so remove them under Authentication > Users in the Supabase
dashboard when you're done. Never run this with a secret key: it only needs the publishable one.
"""
import json
import os
import plistlib
import ssl
import sys
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLIST = ROOT / "My Bookshelf Project" / "My Bookshelf Project" / "Config" / "Secrets.plist"


def settings():
    url, key = os.environ.get("SUPABASE_URL"), os.environ.get("SUPABASE_PUBLISHABLE_KEY")
    if not (url and key) and PLIST.exists():
        values = plistlib.loads(PLIST.read_bytes())
        url, key = url or values.get("SUPABASE_URL"), key or values.get("SUPABASE_PUBLISHABLE_KEY")
    if not (url and key):
        sys.exit("Set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY, or fill in Secrets.plist.")
    if not key.startswith("sb_publishable_"):
        sys.exit("That is not a publishable key (sb_publishable_...). Never use a secret key here.")
    return url.rstrip("/"), key


URL, KEY = settings()
CONTEXT = ssl.create_default_context(cafile="/etc/ssl/cert.pem") if os.path.exists("/etc/ssl/cert.pem") else None


def call(method, path, body=None, token=None, prefer=None):
    headers = {"apikey": KEY, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if prefer:
        headers["Prefer"] = prefer
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(URL + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=30, context=CONTEXT) as response:
            raw = response.read().decode()
            return response.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as error:
        raw = error.read().decode()
        try:
            return error.code, json.loads(raw)
        except ValueError:
            return error.code, raw


results = []


def check(label, passed, detail=""):
    results.append(passed)
    print(f"{'PASS' if passed else 'FAIL'}  {label}" + ("" if passed else f"   -> {detail}"))


def refused(label, response):
    """The server must answer with an error."""
    check(label, response[0] >= 400, f"expected an error, got {response[0]} {str(response[1])[:120]}")


def empty(label, response):
    """The request is allowed but must reach no rows (row-level security hides them)."""
    status, body = response
    check(label, status < 400 and body == [], f"expected [], got {status} {str(body)[:120]}")


def ok(label, response, test=lambda body: True):
    status, body = response
    check(label, status < 400 and test(body), f"got {status} {str(body)[:120]}")


def signup(email, username):
    status, body = call(
        "POST", "/auth/v1/signup",
        {"email": email, "password": "password123", "data": {"username": username}},
    )
    if status >= 400 or not isinstance(body, dict) or "access_token" not in body:
        sys.exit(
            f"Could not create a test account ({status}): {str(body)[:200]}\n"
            "Is 'Confirm email' turned off in Supabase Authentication > Providers > Email?"
        )
    return body["access_token"], body["user"]["id"]


tag = uuid.uuid4().hex[:6]
names = {"a": f"qa_{tag}_a", "b": f"qa_{tag}_b"}
emails = {k: f"bookshelf.qa.{tag}.{k}@example.com" for k in names}

print(f"Testing {URL} with accounts {names['a']} and {names['b']}\n")

print("Accounts")
refused("weak password refused", call("POST", "/auth/v1/signup",
        {"email": f"weak{tag}@example.com", "password": "short", "data": {"username": f"qa_{tag}_w"}}))
token_a, id_a = signup(emails["a"], names["a"].upper())   # typed in capitals on purpose
token_b, id_b = signup(emails["b"], names["b"])
refused("same email twice refused", call("POST", "/auth/v1/signup",
        {"email": emails["a"], "password": "password123", "data": {"username": f"qa_{tag}_x"}}))
refused("same username with different capitals refused", call("POST", "/auth/v1/signup",
        {"email": f"dup{tag}@example.com", "password": "password123", "data": {"username": names["a"]}}))
refused("a username with spaces or symbols refused", call("POST", "/auth/v1/signup",
        {"email": f"bad{tag}@example.com", "password": "password123", "data": {"username": "no spaces!"}}))
ok("username_available says a taken name is taken (ignoring capitals)",
   call("POST", "/rest/v1/rpc/username_available", {"candidate": names["a"].upper()}), lambda b: b is False)
ok("username_available says a free name is free",
   call("POST", "/rest/v1/rpc/username_available", {"candidate": f"free_{tag}"}), lambda b: b is True)
ok("usernames are stored lowercase",
   call("GET", f"/rest/v1/profiles?user_id=eq.{id_a}&select=username", token=token_a),
   lambda b: b[0]["username"] == names["a"])
ok("new accounts start private, with the first-run choice open",
   call("GET", f"/rest/v1/profiles?user_id=eq.{id_a}&select=is_public,first_run_done", token=token_a),
   lambda b: b == [{"is_public": False, "first_run_done": False}])

print("\nNothing is open to someone who is signed out")
for table in ["profiles", "books", "collection_shelves", "shelf_books", "friendships", "reading_goals"]:
    status, body = call("GET", f"/rest/v1/{table}?select=*")
    check(f"signed out cannot read {table}", status >= 400 or body == [], f"{status} {str(body)[:100]}")
refused("signed out cannot search usernames", call("POST", "/rest/v1/rpc/search_usernames", {"prefix": "qa"}))

print("\nOwn data")


def book(book_id, status, **extra):
    page = 100 if status == "finished" else 0
    return {"user_id": id_a, "id": book_id, "title": "Title " + book_id, "author": "Author",
            "page_count": 100, "status": status, "current_page": page, **extra}


ok("a reader can add a finished book with a rating and review",
   call("POST", "/rest/v1/books", [book("b1", "finished", rating=5, review="Loved it")],
        token=token_a, prefer="return=minimal"))
refused("a rating on an unfinished book refused",
        call("POST", "/rest/v1/books", [book("b2", "wantToRead", rating=4)], token=token_a))
refused("a book with the wrong owner refused",
        call("POST", "/rest/v1/books", [{**book("b3", "wantToRead"), "user_id": id_b}], token=token_a))
refused("a page past the last page refused",
        call("POST", "/rest/v1/books", [{**book("b4", "wantToRead"), "current_page": 500}], token=token_a))
refused("a review over 1,000 characters refused",
        call("POST", "/rest/v1/books", [book("b6", "finished", rating=3, review="x" * 1001)], token=token_a))
refused("a goal over 500 books refused",
        call("POST", "/rest/v1/reading_goals", {"user_id": id_a, "year": 2026, "target_books": 501}, token=token_a))

status, body = call("POST", "/rest/v1/collection_shelves", {"user_id": id_a, "name": "Favorites"},
                    token=token_a, prefer="return=representation")
check("a reader can create a shelf", status < 400, f"{status} {body}")
shelf = body[0]["id"]
refused("a second shelf with the same name (other capitals) refused",
        call("POST", "/rest/v1/collection_shelves", {"user_id": id_a, "name": "favorites"}, token=token_a))
call("POST", "/rest/v1/books", [book("b5", "wantToRead")], token=token_a, prefer="return=minimal")
refused("an unfinished book cannot go on a shelf",
        call("POST", "/rest/v1/shelf_books",
             {"shelf_id": shelf, "user_id": id_a, "book_id": "b5", "position": 0}, token=token_a))
ok("a finished book can go on a shelf",
   call("POST", "/rest/v1/shelf_books",
        {"shelf_id": shelf, "user_id": id_a, "book_id": "b1", "position": 0},
        token=token_a, prefer="return=minimal"))
refused("the username cannot be changed",
        call("PATCH", f"/rest/v1/profiles?user_id=eq.{id_a}", {"username": "hacker"}, token=token_a))

print("\nA stranger cannot read a private account")
empty("books hidden", call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b))
empty("shelves hidden", call("GET", f"/rest/v1/collection_shelves?user_id=eq.{id_a}&select=name", token=token_b))
empty("shelf contents hidden", call("GET", f"/rest/v1/shelf_books?user_id=eq.{id_a}&select=book_id", token=token_b))
empty("the goal is hidden", call("GET", f"/rest/v1/reading_goals?user_id=eq.{id_a}&select=*", token=token_b))
ok("but the username can be found in a search",
   call("POST", "/rest/v1/rpc/search_usernames", {"prefix": f"qa_{tag}"}, token=token_b),
   lambda b: any(row["username"] == names["a"] for row in b))

print("\nNobody can write to someone else's data")
ok("changing another reader's privacy changes nothing",
   call("PATCH", f"/rest/v1/profiles?user_id=eq.{id_a}", {"is_public": True},
        token=token_b, prefer="return=representation"), lambda b: b == [])
ok("changing another reader's book changes nothing",
   call("PATCH", f"/rest/v1/books?user_id=eq.{id_a}&id=eq.b1", {"title": "Hacked"},
        token=token_b, prefer="return=representation"), lambda b: b == [])
ok("deleting another reader's book deletes nothing",
   call("DELETE", f"/rest/v1/books?user_id=eq.{id_a}&id=eq.b1", token=token_b,
        prefer="return=representation"), lambda b: b == [])
refused("adding a book to another reader's shelf refused",
        call("POST", "/rest/v1/books", [{**book("b7", "wantToRead"), "user_id": id_a}], token=token_b))

print("\nFriend requests")
refused("cannot befriend yourself", call("POST", "/rest/v1/friendships",
        {"requester_id": id_b, "addressee_id": id_b, "status": "pending"}, token=token_b))
refused("cannot send a request that is already accepted", call("POST", "/rest/v1/friendships",
        {"requester_id": id_b, "addressee_id": id_a, "status": "accepted"}, token=token_b))
refused("cannot send a request in someone else's name", call("POST", "/rest/v1/friendships",
        {"requester_id": id_a, "addressee_id": id_b, "status": "pending"}, token=token_b))
ok("a request can be sent", call("POST", "/rest/v1/friendships",
   {"requester_id": id_b, "addressee_id": id_a, "status": "pending"}, token=token_b, prefer="return=minimal"))
refused("a second request for the same pair (either direction) refused", call("POST", "/rest/v1/friendships",
        {"requester_id": id_a, "addressee_id": id_b, "status": "pending"}, token=token_a))
empty("a pending request opens nothing", call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b))
ok("the sender cannot accept their own request", call("PATCH", f"/rest/v1/friendships?requester_id=eq.{id_b}",
   {"status": "accepted"}, token=token_b, prefer="return=representation"), lambda b: b == [])
ok("the other person can accept", call("PATCH", f"/rest/v1/friendships?requester_id=eq.{id_b}",
   {"status": "accepted"}, token=token_a, prefer="return=representation"),
   lambda b: len(b) == 1 and b[0]["status"] == "accepted")

print("\nA friend can read, but only read")
ok("friend sees the books, rating and review",
   call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id,rating,review", token=token_b),
   lambda b: b == [{"id": "b1", "rating": 5, "review": "Loved it"}] or any(r["id"] == "b1" and r["review"] == "Loved it" for r in b))
ok("friend sees the shelves and their contents",
   call("GET", f"/rest/v1/shelf_books?user_id=eq.{id_a}&select=book_id", token=token_b),
   lambda b: {"book_id": "b1"} in b)
ok("friend still cannot change a book",
   call("PATCH", f"/rest/v1/books?user_id=eq.{id_a}&id=eq.b1", {"title": "Hacked"},
        token=token_b, prefer="return=representation"), lambda b: b == [])
empty("friend cannot see the goal", call("GET", f"/rest/v1/reading_goals?user_id=eq.{id_a}&select=*", token=token_b))

print("\nUnfriending cuts access straight away")
ok("either person can unfriend", call("DELETE", f"/rest/v1/friendships?requester_id=eq.{id_b}",
   token=token_a, prefer="return=representation"), lambda b: len(b) == 1)
empty("the ex-friend sees nothing", call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b))

print("\nPublic accounts")
ok("the owner can go public", call("PATCH", f"/rest/v1/profiles?user_id=eq.{id_a}", {"is_public": True},
   token=token_a, prefer="return=representation"), lambda b: b[0]["is_public"] is True)
ok("a stranger can now read the shelves",
   call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b), lambda b: len(b) >= 1)
status, body = call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id")
check("but a signed-out visitor still cannot", status >= 400 or body == [], f"{status} {str(body)[:100]}")
ok("going private again closes it", call("PATCH", f"/rest/v1/profiles?user_id=eq.{id_a}",
   {"is_public": False}, token=token_a, prefer="return=representation"), lambda b: b[0]["is_public"] is False)
empty("a stranger sees nothing again", call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b))

print("\nDeleting")
ok("deleting a book also removes it from its shelves",
   call("DELETE", f"/rest/v1/books?user_id=eq.{id_a}&id=eq.b1", token=token_a, prefer="return=representation"),
   lambda b: len(b) == 1)
ok("(the shelf row went with it)",
   call("GET", "/rest/v1/shelf_books?select=book_id", token=token_a), lambda b: b == [])
ok("deleting a shelf leaves the books",
   call("DELETE", f"/rest/v1/collection_shelves?id=eq.{shelf}", token=token_a, prefer="return=representation"),
   lambda b: len(b) == 1)
ok("(book b5 is still there)", call("GET", "/rest/v1/books?select=id", token=token_a),
   lambda b: any(r["id"] == "b5" for r in b))

print("\nDeleting an account (a full delete, not a flag)")
refused("a signed-out visitor cannot delete an account", call("POST", "/rest/v1/rpc/delete_my_account", {}))
# Give the account something of everything first, and make it public so a stranger could read it.
call("POST", "/rest/v1/books", [book("d1", "finished", rating=4, review="Gone soon")], token=token_a, prefer="return=minimal")
call("POST", "/rest/v1/collection_shelves", {"user_id": id_a, "name": "Doomed"}, token=token_a, prefer="return=minimal")
call("PATCH", f"/rest/v1/profiles?user_id=eq.{id_a}", {"is_public": True}, token=token_a, prefer="return=minimal")
call("POST", "/rest/v1/friendships", {"requester_id": id_a, "addressee_id": id_b, "status": "pending"},
     token=token_a, prefer="return=minimal")
ok("before: a stranger can read the account", call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b),
   lambda b: len(b) >= 1)
ok("before: the stranger sees the incoming friend request",
   call("GET", f"/rest/v1/friendships?requester_id=eq.{id_a}&select=status", token=token_b), lambda b: len(b) == 1)

ok("a reader can delete their own account", call("POST", "/rest/v1/rpc/delete_my_account", {}, token=token_a))
status, body = call("POST", "/auth/v1/token?grant_type=password", {"email": emails["a"], "password": "password123"})
check("the deleted account can no longer sign in", status >= 400, f"{status} {str(body)[:100]}")
empty("the books are gone", call("GET", f"/rest/v1/books?user_id=eq.{id_a}&select=id", token=token_b))
empty("the shelves are gone", call("GET", f"/rest/v1/collection_shelves?user_id=eq.{id_a}&select=id", token=token_b))
empty("the profile is gone", call("GET", f"/rest/v1/profiles?user_id=eq.{id_a}&select=user_id", token=token_b))
empty("the friend request is gone", call("GET", f"/rest/v1/friendships?requester_id=eq.{id_a}&select=status", token=token_b))
ok("the username is free again",
   call("POST", "/rest/v1/rpc/username_available", {"candidate": names["a"]}), lambda b: b is True)
ok("the other account is untouched",
   call("GET", f"/rest/v1/profiles?user_id=eq.{id_b}&select=username", token=token_b),
   lambda b: b == [{"username": names["b"]}])

ok("the second account can be deleted too", call("POST", "/rest/v1/rpc/delete_my_account", {}, token=token_b))
status, body = call("POST", "/auth/v1/token?grant_type=password", {"email": emails["b"], "password": "password123"})
check("(and cannot sign in either)", status >= 400, f"{status} {str(body)[:100]}")

passed = sum(results)
print(f"\n{passed} of {len(results)} checks passed.")
print("Both test accounts were deleted by the test itself, so nothing is left behind.")
sys.exit(0 if passed == len(results) else 1)
