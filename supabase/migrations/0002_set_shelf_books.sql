-- Run this once in the Supabase SQL editor (after 0001_init.sql).
--
-- Puts a Collection shelf's books in one step: removes the ones that were taken off, keeps the
-- order of the ones already there, and adds the new ones. Doing it in the database makes a
-- reorder or a change of shelves all-or-nothing, so the shelf can never be left half updated.
--
-- It runs as the signed-in reader (not as an administrator), so every row-level security
-- policy and the "only finished books can be shelved" rule still apply. Books that were
-- reopened after being shelved stay on their shelf, as the app intends.

create or replace function public.set_shelf_books(p_shelf uuid, p_books text[])
returns void
language plpgsql
set search_path = ''
as $$
declare
    v_user uuid := (select auth.uid());
begin
    if v_user is null or not exists (
        select 1 from public.collection_shelves s where s.id = p_shelf and s.user_id = v_user
    ) then
        raise exception 'Shelf not found';
    end if;

    delete from public.shelf_books sb
    where sb.shelf_id = p_shelf and not (sb.book_id = any (p_books));

    update public.shelf_books sb
    set position = t.ord::integer
    from unnest(p_books) with ordinality as t (book_id, ord)
    where sb.shelf_id = p_shelf and sb.book_id = t.book_id;

    insert into public.shelf_books (shelf_id, user_id, book_id, position)
    select p_shelf, v_user, t.book_id, t.ord::integer
    from unnest(p_books) with ordinality as t (book_id, ord)
    where not exists (
        select 1 from public.shelf_books sb where sb.shelf_id = p_shelf and sb.book_id = t.book_id
    );
end;
$$;

revoke execute on function public.set_shelf_books(uuid, text[]) from public, anon;
grant execute on function public.set_shelf_books(uuid, text[]) to authenticated;
