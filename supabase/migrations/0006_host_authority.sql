-- Proposed only. The original policies allow members to act as the host via REST.
-- Use invoker RLS on crews and sessions. No new privileged functions or grants.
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

-- A ballot must reference a visible pick in the same session on insert AND update.
alter policy votes_insert on public.votes with check (
  user_id = (select auth.uid()) and exists (
    select 1 from public.picks p where p.id = votes.pick_id and p.session_id = votes.session_id
      and p.shown_at is not null
  )
);
alter policy votes_update on public.votes with check (
  user_id = (select auth.uid()) and exists (
    select 1 from public.picks p where p.id = votes.pick_id and p.session_id = votes.session_id
      and p.shown_at is not null
  )
);
