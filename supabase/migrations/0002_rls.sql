-- Row level security: users only see crews they belong to
create schema if not exists private;
grant usage on schema private to authenticated;

create or replace function private.is_crew_member(p_crew_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.crew_members m
    where m.crew_id = p_crew_id and m.user_id = (select auth.uid())
  );
$$;

create or replace function private.is_session_member(p_session_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.sessions s
    join public.crew_members m on m.crew_id = s.crew_id
    where s.id = p_session_id and m.user_id = (select auth.uid())
  );
$$;

create or replace function private.shares_crew_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.crew_members a
    join public.crew_members b on b.crew_id = a.crew_id
    where a.user_id = (select auth.uid()) and b.user_id = p_user_id
  );
$$;

revoke execute on all functions in schema private from public, anon;
grant execute on all functions in schema private to authenticated;

alter table public.profiles enable row level security;
alter table public.crews enable row level security;
alter table public.crew_members enable row level security;
alter table public.sessions enable row level security;
alter table public.picks enable row level security;
alter table public.votes enable row level security;
alter table public.visits enable row level security;
alter table public.quests enable row level security;
alter table public.quest_completions enable row level security;

-- profiles
create policy profiles_select on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select private.shares_crew_with(id)));
create policy profiles_insert on public.profiles for insert to authenticated
  with check (id = (select auth.uid()));
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- crews (insert only via create_crew RPC)
create policy crews_select on public.crews for select to authenticated
  using ((select private.is_crew_member(id)));
create policy crews_update on public.crews for update to authenticated
  using (host_id = (select auth.uid())) with check (host_id = (select auth.uid()));
create policy crews_delete on public.crews for delete to authenticated
  using (host_id = (select auth.uid()));
revoke update on public.crews from authenticated;
grant update (name) on public.crews to authenticated;

-- crew_members (insert only via RPCs; members edit only their own ready/location fields)
create policy crew_members_select on public.crew_members for select to authenticated
  using ((select private.is_crew_member(crew_id)));
create policy crew_members_update on public.crew_members for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy crew_members_delete on public.crew_members for delete to authenticated
  using (
    user_id = (select auth.uid())
    or exists (select 1 from public.crews c where c.id = crew_id and c.host_id = (select auth.uid()))
  );
revoke update on public.crew_members from authenticated;
grant update (is_ready, lat, lon, city, country, location_updated_at) on public.crew_members to authenticated;

-- sessions
create policy sessions_select on public.sessions for select to authenticated
  using ((select private.is_crew_member(crew_id)));
create policy sessions_insert on public.sessions for insert to authenticated
  with check ((select private.is_crew_member(crew_id)));
create policy sessions_update on public.sessions for update to authenticated
  using ((select private.is_crew_member(crew_id))) with check ((select private.is_crew_member(crew_id)));

-- picks
create policy picks_select on public.picks for select to authenticated
  using ((select private.is_session_member(session_id)));
create policy picks_insert on public.picks for insert to authenticated
  with check ((select private.is_session_member(session_id)));
create policy picks_update on public.picks for update to authenticated
  using ((select private.is_session_member(session_id))) with check ((select private.is_session_member(session_id)));

-- votes
create policy votes_select on public.votes for select to authenticated
  using ((select private.is_session_member(session_id)));
create policy votes_insert on public.votes for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_session_member(session_id)));
create policy votes_update on public.votes for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy votes_delete on public.votes for delete to authenticated
  using (user_id = (select auth.uid()));

-- visits
create policy visits_select on public.visits for select to authenticated
  using ((select private.is_crew_member(crew_id)));
create policy visits_insert on public.visits for insert to authenticated
  with check ((select private.is_crew_member(crew_id)));

-- quests: read-only catalog
create policy quests_select on public.quests for select to authenticated using (true);

-- quest_completions
create policy quest_completions_select on public.quest_completions for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_crew_member(crew_id)));
create policy quest_completions_insert on public.quest_completions for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_crew_member(crew_id)));

-- anon (not signed in) gets nothing
revoke all on all tables in schema public from anon;
