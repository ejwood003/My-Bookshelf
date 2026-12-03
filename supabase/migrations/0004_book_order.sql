-- Run this once in the Supabase SQL editor (after 0003_set_shelf_order.sql), BEFORE using the
-- new app version.
--
-- Lets the reader drag the books on a Queue shelf (Currently Reading, Want to Read, Finished)
-- into their own order. The order is stored on each book as `position` (0 is first). Books
-- with no position follow the ones that have one, most relevant first.

alter table public.books
    add column position integer check (position is null or position >= 0);

-- A book that moves to another shelf loses its place on the old one. This is the books_guard
-- from 0001 with that one rule added at the top.
create or replace function public.books_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if tg_op = 'UPDATE' and new.status is distinct from old.status and new.position is not distinct from old.position then
        new.position := null;
    end if;

    if new.status <> 'finished' then
        if tg_op = 'INSERT' and (new.rating is not null or new.review is not null) then
            raise exception 'Only a finished book can have a rating or review';
        end if;
        if tg_op = 'UPDATE'
           and (new.rating is distinct from old.rating or new.review is distinct from old.review) then
            raise exception 'Only a finished book can have a rating or review';
        end if;
    end if;

    if new.review is not null and btrim(new.review) = '' then
        new.review := null;
    end if;

    if tg_op = 'INSERT' then
        if new.review is not null then
            new.review_updated_at := now();
        end if;
    elsif new.review is distinct from old.review then
        new.review_updated_at := case when new.review is null then null else now() end;
    end if;

    return new;
end;
$$;

-- Puts these books in this order (0, 1, 2, ...) in one step. It runs as the signed-in reader,
-- so it can only ever reorder their own books.
create or replace function public.set_book_order(p_books text[])
returns void
language plpgsql
set search_path = ''
as $$
begin
    update public.books b
    set position = (t.ord - 1)::integer
    from unnest(p_books) with ordinality as t (id, ord)
    where b.id = t.id
      and b.user_id = (select auth.uid());
end;
$$;

revoke execute on function public.set_book_order(text[]) from public, anon;
grant execute on function public.set_book_order(text[]) to authenticated;
