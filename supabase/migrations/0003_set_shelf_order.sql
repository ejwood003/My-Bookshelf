-- Run this once in the Supabase SQL editor (after 0002_set_shelf_books.sql).
--
-- Puts the reader's Collection shelves in the order the app sends, in one step, so moving a
-- shelf up or down is all-or-nothing. It runs as the signed-in reader, so row-level security
-- still applies: it can only reorder the caller's own shelves.

create or replace function public.set_shelf_order(p_shelves uuid[])
returns void
language plpgsql
set search_path = ''
as $$
begin
    update public.collection_shelves s
    set position = (t.ord - 1)::integer
    from unnest(p_shelves) with ordinality as t (id, ord)
    where s.id = t.id
      and s.user_id = (select auth.uid());
end;
$$;

revoke execute on function public.set_shelf_order(uuid[]) from public, anon;
grant execute on function public.set_shelf_order(uuid[]) to authenticated;
