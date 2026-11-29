-- =====================================================================
--  Update: musicians can add songs and sample links to a service's song list
--  Run ONCE in Supabase: SQL Editor → New query → paste this file → Run.
--  Safe to run again. Already included in schema.sql for new installs.
-- =====================================================================

-- One row per addition. data holds: service, kind ("hymn" or "link"), the song
-- details or the song the link is for, the link, a note, and who added it.
create table if not exists public.hymn_adds (
  id         text primary key,
  data       jsonb not null check (pg_column_size(data) < 4000),
  updated_at timestamptz not null default now()
);
alter table public.hymn_adds enable row level security;

drop policy if exists hymn_adds_read       on public.hymn_adds;
drop policy if exists hymn_adds_add        on public.hymn_adds;
drop policy if exists hymn_adds_remove     on public.hymn_adds;
drop policy if exists hymn_adds_dir_update on public.hymn_adds;

-- Everyone on the musician list can see additions.
create policy hymn_adds_read on public.hymn_adds for select to authenticated
  using (public.is_member());
-- Anyone on the list can add, always as themselves.
create policy hymn_adds_add on public.hymn_adds for insert to authenticated
  with check (public.is_member() and data ->> 'uid' = auth.uid()::text);
-- Musicians can remove only their own additions; directors can remove any.
create policy hymn_adds_remove on public.hymn_adds for delete to authenticated
  using (data ->> 'uid' = auth.uid()::text or public.is_director());
-- Only directors can change an addition.
create policy hymn_adds_dir_update on public.hymn_adds for update to authenticated
  using (public.is_director()) with check (public.is_director());

-- Live updates, so a new link shows up on everyone's screen right away.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'hymn_adds') then
    alter publication supabase_realtime add table public.hymn_adds;
  end if;
end $$;
