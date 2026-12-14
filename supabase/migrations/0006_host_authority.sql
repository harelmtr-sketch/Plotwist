-- Supersedes the 0002 write policies for host authority and ballot validity.
-- The approval RPC runs under the caller's existing table privileges and RLS.
alter policy sessions_insert on public.sessions with check (
  created_by = (select auth.uid()) and exists (
    select 1 from public.crews c where c.id = sessions.crew_id and c.host_id = (select auth.uid())
  )
);
alter policy sessions_update on public.sessions using (
  exists (select 1 from public.crews c where c.id = sessions.crew_id and c.host_id = (select auth.uid()))
) with check (
  exists (select 1 from public.crews c where c.id = sessions.crew_id and c.host_id = (select auth.uid()))
);

alter policy picks_insert on public.picks with check (
  exists (select 1 from public.sessions s join public.crews c on c.id = s.crew_id
          where s.id = picks.session_id and c.host_id = (select auth.uid()))
);
alter policy picks_update on public.picks using (
  exists (select 1 from public.sessions s join public.crews c on c.id = s.crew_id
          where s.id = picks.session_id and c.host_id = (select auth.uid()))
) with check (
  exists (select 1 from public.sessions s join public.crews c on c.id = s.crew_id
          where s.id = picks.session_id and c.host_id = (select auth.uid()))
);
alter policy visits_insert on public.visits with check (
  exists (select 1 from public.crews c where c.id = visits.crew_id and c.host_id = (select auth.uid()))
  and (session_id is null or exists (
    select 1 from public.sessions s where s.id = visits.session_id and s.crew_id = visits.crew_id
  ))
);

alter policy votes_insert on public.votes
  with check (
    user_id = (select auth.uid())
    and (select private.is_session_member(votes.session_id))
    and exists (
      select 1 from public.picks p
      join public.sessions s on s.id = p.session_id
      where p.id = votes.pick_id and p.session_id = votes.session_id
        and p.shown_at is not null and s.status = 'voting'
    )
  );
alter policy votes_update on public.votes
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and (select private.is_session_member(votes.session_id))
    and exists (
      select 1 from public.picks p
      join public.sessions s on s.id = p.session_id
      where p.id = votes.pick_id and p.session_id = votes.session_id
        and p.shown_at is not null and s.status = 'voting'
    )
  );

create or replace function public.commit_destination(p_session_id uuid, p_pick_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  target_crew uuid;
  chosen public.picks%rowtype;
begin
  -- Claim the voting round under host RLS. Concurrent approvals cannot both win.
  update public.sessions
  set status = 'locked'
  where id = p_session_id and status = 'voting'
  returning crew_id into target_crew;
  if not found then
    raise exception 'Voting session unavailable';
  end if;

  select * into chosen
  from public.picks
  where id = p_pick_id and session_id = p_session_id and shown_at is not null
  for share;
  if not found then
    raise exception 'Pick is not visible in this session';
  end if;

  -- Any error, including a failed visit insert, rolls back the session lock.
  insert into public.visits (id, crew_id, session_id, place_name, lat, lon, place_key, category)
  values (chosen.id, target_crew, p_session_id, chosen.name, chosen.lat, chosen.lon,
          lower(chosen.name) || '|' || round(chosen.lat::numeric, 4) || '|' || round(chosen.lon::numeric, 4),
          chosen.category);
end;
$$;

revoke execute on function public.commit_destination(uuid, uuid) from public, anon;
grant execute on function public.commit_destination(uuid, uuid) to authenticated;
