-- My Bookshelf, Project 2: initial schema.
--
-- Run this once in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.
-- It creates the tables, the rules that keep the data valid, the helper functions, and the
-- row-level security (RLS) policies that decide who can see and change what.
--
-- Privacy in one sentence: every table is locked to signed-in users, and a reader's books and
-- shelves can be read by the owner, by an accepted friend, or by anyone signed in if the owner
-- made the account public. Only the owner can ever change them.

-- ---------------------------------------------------------------------------------------------
-- Profiles: one row per account (created automatically when the Auth user is created)
-- ---------------------------------------------------------------------------------------------

create table public.profiles (
    user_id        uuid primary key references auth.users (id) on delete cascade,
    username       text not null,
    is_public      boolean not null default false,
    first_run_done boolean not null default false,
    created_at     timestamptz not null default now(),
    constraint profiles_username_format check (username ~ '^[a-z0-9_]{3,20}$')
);

-- Usernames are unique regardless of upper or lower case. This index is the real guard: two
-- people signing up with the same name at once cannot both get it.
create unique index profiles_username_lower_key on public.profiles (lower(username));

-- ---------------------------------------------------------------------------------------------
-- Friendships: one row per pair of people
-- ---------------------------------------------------------------------------------------------

create table public.friendships (
    requester_id uuid not null references public.profiles (user_id) on delete cascade,
    addressee_id uuid not null references public.profiles (user_id) on delete cascade,
    status       text not null default 'pending' check (status in ('pending', 'accepted')),
    created_at   timestamptz not null default now(),
    primary key (requester_id, addressee_id),
    constraint friendships_not_self check (requester_id <> addressee_id)
);

-- One row per pair no matter who asked first, so there are no duplicate or crossed requests.
create unique index friendships_pair_key on public.friendships (
    least(requester_id, addressee_id),
    greatest(requester_id, addressee_id)
);
create index friendships_addressee_idx on public.friendships (addressee_id);

-- ---------------------------------------------------------------------------------------------
-- Helper functions used by the policies below
-- ---------------------------------------------------------------------------------------------

-- True when two people have an accepted friendship, whoever sent the request.
create function public.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.friendships f
        where f.status = 'accepted'
          and ((f.requester_id = a and f.addressee_id = b)
            or (f.requester_id = b and f.addressee_id = a))
    );
$$;

-- True when the signed-in user may read `owner`'s shelves: it is them, an accepted friend,
-- or the owner's account is public. A signed-out caller has no uid, so this is false.
create function public.can_view(owner uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select
        (select auth.uid()) is not null
        and (
            owner = (select auth.uid())
            or public.are_friends(owner, (select auth.uid()))
            or exists (select 1 from public.profiles p where p.user_id = owner and p.is_public)
        );
$$;

-- The sign-up form asks this before creating an account. It answers yes or no and nothing
-- else, so it is the one thing a signed-out person can ask the server.
create function public.username_available(candidate text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select
        lower(trim(candidate)) ~ '^[a-z0-9_]{3,20}$'
        and not exists (
            select 1 from public.profiles p where lower(p.username) = lower(trim(candidate))
        );
$$;

-- Friends tab search: usernames that start with what was typed (2 characters or more),
-- never the caller, at most 20. Runs with the caller's rights, so it only sees what RLS allows.
create function public.search_usernames(prefix text)
returns table (user_id uuid, username text, is_public boolean)
language sql
stable
security invoker
set search_path = ''
as $$
    select p.user_id, p.username, p.is_public
    from public.profiles p
    where char_length(trim(prefix)) >= 2
      and p.user_id <> (select auth.uid())
      and starts_with(p.username, lower(trim(prefix)))
    order by p.username
    limit 20;
$$;

-- ---------------------------------------------------------------------------------------------
-- Creating a profile (and a starting goal) when someone signs up
-- ---------------------------------------------------------------------------------------------

create table public.reading_goals (
    user_id      uuid primary key references public.profiles (user_id) on delete cascade,
    year         integer not null check (year between 2000 and 2100),
    target_books integer not null default 20 check (target_books between 1 and 500)
);

-- The app sends the chosen username as user metadata at sign-up. If it is missing, malformed
-- or taken, this raises and the sign-up fails instead of making an account with no username.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    insert into public.profiles (user_id, username)
    values (new.id, lower(trim(new.raw_user_meta_data ->> 'username')));

    insert into public.reading_goals (user_id, year)
    values (new.id, extract(year from now())::integer);

    return new;
end;
$$;

create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------------------------
-- Books
-- ---------------------------------------------------------------------------------------------

-- The id is text, not a uuid, because the sample books use fixed ids such as 'hobbit', which
-- is how the app finds their bundled covers. Each reader has their own copy of every book.
create table public.books (
    user_id               uuid not null references public.profiles (user_id) on delete cascade,
    id                    text not null check (char_length(id) between 1 and 64),
    title                 text not null check (char_length(title) between 1 and 200),
    author                text not null check (char_length(author) between 1 and 120),
    genre                 text not null default 'Unsorted' check (char_length(genre) <= 60),
    page_count            integer not null check (page_count between 1 and 10000),
    status                text not null check (status in ('currentlyReading', 'wantToRead', 'finished')),
    current_page          integer not null default 0,
    blurb                 text not null default '' check (char_length(blurb) <= 500),
    moods                 text[] not null default '{}' check (cardinality(moods) <= 10),
    cover_palette         text not null default 'clay' check (cover_palette in (
                              'clay', 'sage', 'indigo', 'plum', 'amber', 'teal',
                              'rust', 'slate', 'moss', 'cocoa', 'sand', 'ink')),
    cover_image_url       text check (cover_image_url is null
                              or (char_length(cover_image_url) <= 500 and cover_image_url ~ '^https?://')),
    date_added            timestamptz not null default now(),
    date_started          timestamptz,
    date_finished         timestamptz,
    rating                integer check (rating between 1 and 5),
    review                text check (char_length(review) <= 1000),
    review_updated_at     timestamptz,
    last_skipped_at       timestamptz,
    page_before_finishing integer check (page_before_finishing >= 0),
    primary key (user_id, id),
    constraint books_page_within_book check (current_page >= 0 and current_page <= page_count)
);

create index books_user_status_idx on public.books (user_id, status);

-- A rating or review can only be written while the book is finished. They are kept (not
-- cleared) if the book is later read again, so only a change to them is checked.
create function public.books_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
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

create trigger books_guard
    before insert or update on public.books
    for each row execute function public.books_guard();

-- ---------------------------------------------------------------------------------------------
-- Collection shelves (the reader's own shelves for finished books)
-- ---------------------------------------------------------------------------------------------

create table public.collection_shelves (
    id         uuid primary key default gen_random_uuid(),
    user_id    uuid not null references public.profiles (user_id) on delete cascade,
    name       text not null check (char_length(name) between 1 and 40 and name = btrim(name)),
    position   integer not null default 0,
    created_at timestamptz not null default now(),
    unique (id, user_id)
);

-- A shelf name is unique per reader, ignoring case.
create unique index collection_shelves_name_key on public.collection_shelves (user_id, lower(name));

-- At most 20 shelves per reader.
create function public.collection_shelves_limit()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if (select count(*) from public.collection_shelves s where s.user_id = new.user_id) >= 20 then
        raise exception 'You can have up to 20 shelves';
    end if;
    return new;
end;
$$;

create trigger collection_shelves_limit
    before insert on public.collection_shelves
    for each row execute function public.collection_shelves_limit();

-- Shelves are tags: the same book can sit on several shelves. Deleting a shelf or a book
-- removes only these rows, never the other side.
create table public.shelf_books (
    shelf_id uuid not null,
    user_id  uuid not null,
    book_id  text not null,
    position integer not null default 0,
    primary key (shelf_id, book_id),
    foreign key (shelf_id, user_id) references public.collection_shelves (id, user_id) on delete cascade,
    foreign key (user_id, book_id) references public.books (user_id, id) on delete cascade
);

create index shelf_books_user_idx on public.shelf_books (user_id);

-- Only finished books can be put on a shelf.
create function public.shelf_books_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if not exists (
        select 1 from public.books b
        where b.user_id = new.user_id and b.id = new.book_id and b.status = 'finished'
    ) then
        raise exception 'Only a finished book can be added to a shelf';
    end if;
    return new;
end;
$$;

create trigger shelf_books_guard
    before insert on public.shelf_books
    for each row execute function public.shelf_books_guard();

-- ---------------------------------------------------------------------------------------------
-- Table privileges: signed-out users get nothing; signed-in users get only what they need
-- ---------------------------------------------------------------------------------------------

revoke all on public.profiles, public.friendships, public.reading_goals, public.books,
              public.collection_shelves, public.shelf_books
    from anon, authenticated;

-- A reader can change only these two things about their profile. The username is permanent.
grant select on public.profiles to authenticated;
grant update (is_public, first_run_done) on public.profiles to authenticated;

grant select, insert, delete on public.friendships to authenticated;
grant update (status) on public.friendships to authenticated;

grant select, insert, update on public.reading_goals to authenticated;
grant select, insert, update, delete on public.books to authenticated;
grant select, insert, update, delete on public.collection_shelves to authenticated;
grant select, insert, update, delete on public.shelf_books to authenticated;

revoke execute on function public.are_friends(uuid, uuid) from public, anon;
revoke execute on function public.can_view(uuid) from public, anon;
revoke execute on function public.search_usernames(text) from public, anon;
revoke execute on function public.username_available(text) from public;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
grant execute on function public.are_friends(uuid, uuid) to authenticated;
grant execute on function public.can_view(uuid) to authenticated;
grant execute on function public.search_usernames(text) to authenticated;
grant execute on function public.username_available(text) to anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------------------------

alter table public.profiles          enable row level security;
alter table public.friendships       enable row level security;
alter table public.reading_goals     enable row level security;
alter table public.books             enable row level security;
alter table public.collection_shelves enable row level security;
alter table public.shelf_books       enable row level security;

-- Profiles: any signed-in user can read username and Public/Private (needed for search).
-- Only the owner can update their own row, and only the two columns granted above.
create policy profiles_select on public.profiles
    for select to authenticated
    using (true);

create policy profiles_update_own on public.profiles
    for update to authenticated
    using (user_id = (select auth.uid()))
    with check (user_id = (select auth.uid()));

-- Friendships: either person can see the row. Only the sender can create it, and only as
-- pending. Only the receiver can accept it. Either person can delete it (cancel, decline, unfriend).
create policy friendships_select on public.friendships
    for select to authenticated
    using (requester_id = (select auth.uid()) or addressee_id = (select auth.uid()));

create policy friendships_insert on public.friendships
    for insert to authenticated
    with check (requester_id = (select auth.uid()) and status = 'pending');

create policy friendships_accept on public.friendships
    for update to authenticated
    using (addressee_id = (select auth.uid()) and status = 'pending')
    with check (addressee_id = (select auth.uid()) and status = 'accepted');

create policy friendships_delete on public.friendships
    for delete to authenticated
    using (requester_id = (select auth.uid()) or addressee_id = (select auth.uid()));

-- Yearly goal: owner only.
create policy reading_goals_owner on public.reading_goals
    for all to authenticated
    using (user_id = (select auth.uid()))
    with check (user_id = (select auth.uid()));

-- Books and shelves: readable by whoever can_view() allows, writable only by the owner.
create policy books_select on public.books
    for select to authenticated using (public.can_view(user_id));
create policy books_insert on public.books
    for insert to authenticated with check (user_id = (select auth.uid()));
create policy books_update on public.books
    for update to authenticated
    using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy books_delete on public.books
    for delete to authenticated using (user_id = (select auth.uid()));

create policy collection_shelves_select on public.collection_shelves
    for select to authenticated using (public.can_view(user_id));
create policy collection_shelves_insert on public.collection_shelves
    for insert to authenticated with check (user_id = (select auth.uid()));
create policy collection_shelves_update on public.collection_shelves
    for update to authenticated
    using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy collection_shelves_delete on public.collection_shelves
    for delete to authenticated using (user_id = (select auth.uid()));

create policy shelf_books_select on public.shelf_books
    for select to authenticated using (public.can_view(user_id));
create policy shelf_books_insert on public.shelf_books
    for insert to authenticated with check (user_id = (select auth.uid()));
create policy shelf_books_update on public.shelf_books
    for update to authenticated
    using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy shelf_books_delete on public.shelf_books
    for delete to authenticated using (user_id = (select auth.uid()));
