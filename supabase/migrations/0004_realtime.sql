-- Realtime: lobby readiness, session state, live votes
alter publication supabase_realtime add table public.crew_members;
alter publication supabase_realtime add table public.sessions;
alter publication supabase_realtime add table public.votes;

-- full row on update/delete so clients get old values too
alter table public.crew_members replica identity full;
alter table public.sessions replica identity full;
alter table public.votes replica identity full;
