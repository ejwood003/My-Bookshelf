-- Run this once in the Supabase SQL editor (after 0004_book_order.sql), BEFORE using the new
-- app version.
--
-- Lets a signed-in reader permanently delete their own account from the Profile screen.
--
-- This is a hard delete, not a flag. It removes the row in auth.users, and every other table
-- hangs off that row with "on delete cascade", so one delete removes all of it:
--
--   auth.users (the login: email, password hash, sessions, refresh tokens)
--     -> public.profiles                 (username, privacy setting)
--          -> public.friendships         (every request and friendship, sent or received)
--          -> public.reading_goals
--          -> public.books               (including ratings, reviews and dates)
--          -> public.collection_shelves
--               -> public.shelf_books
--
-- Nothing is kept, and the username becomes free for someone else to take. Other readers
-- simply stop seeing this person (their friend lists lose the row).
--
-- Why a function: the app only holds the publishable key, which cannot delete a user. This
-- function runs with the rights of its owner (security definer) but can only ever delete the
-- caller's own user, because it takes no argument and uses auth.uid().

create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    me uuid := (select auth.uid());
begin
    if me is null then
        raise exception 'Not signed in';
    end if;

    delete from auth.users where id = me;
end;
$$;

-- Only a signed-in reader can ask. A signed-out caller is refused before the function runs.
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
