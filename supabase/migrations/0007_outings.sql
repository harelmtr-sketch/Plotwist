-- Apply separately after staging review. All mutations go through the invitation service.
create table public.outings (
  id uuid primary key,
  host_id uuid not null references auth.users on delete cascade,
  status text not null check (status in ('proposed','confirmed','completed','cancelled')),
  revision integer not null check (revision > 0),
  version integer not null default 1,
  snapshot jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz,
  cancelled_at timestamptz,
  check ((status = 'completed') = (completed_at is not null)),
  check ((status = 'cancelled') = (cancelled_at is not null)),
  unique (id,host_id)
);
create unique index one_current_outing on public.outings(host_id) where status in ('proposed','confirmed');
create index host_journey on public.outings(host_id,completed_at desc);

create table public.outing_revisions (
  outing_id uuid references public.outings on delete cascade,
  revision integer not null,
  snapshot jsonb not null,
  created_at timestamptz not null default now(),
  primary key (outing_id,revision)
);
create table public.outing_invites (
  outing_id uuid primary key references public.outings on delete cascade,
  token_hash text unique not null,
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '90 days',
  revoked_at timestamptz
);
create table public.guest_sessions (
  outing_id uuid references public.outings on delete cascade,
  id uuid default gen_random_uuid(),
  credential_hash text not null,
  expires_at timestamptz not null default now() + interval '90 days',
  primary key (outing_id,id),
  unique (outing_id,credential_hash)
);
create table public.outing_responses (
  outing_id uuid,
  revision integer,
  guest_id uuid,
  display_name text not null check (length(trim(display_name)) between 1 and 40),
  answer text not null check (answer in ('in','not_feeling_it','unavailable')),
  updated_at timestamptz not null default now(),
  primary key (outing_id,revision,guest_id),
  foreign key (outing_id,revision) references public.outing_revisions on delete cascade,
  foreign key (outing_id,guest_id) references public.guest_sessions on delete cascade
);
create table public.quest_instances (
  id uuid primary key,
  host_id uuid not null references auth.users on delete cascade,
  outing_id uuid,
  challenge text not null,
  state text not null check (state in ('active','completed','abandoned')),
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  foreign key (outing_id,host_id) references public.outings(id,host_id) on delete cascade,
  check ((state = 'completed') = (completed_at is not null))
);
create unique index one_current_key on public.quest_instances(host_id) where state='active';

alter table public.outings enable row level security;
alter table public.outing_revisions enable row level security;
alter table public.outing_invites enable row level security;
alter table public.guest_sessions enable row level security;
alter table public.outing_responses enable row level security;
alter table public.quest_instances enable row level security;

revoke all on public.outings, public.outing_revisions, public.outing_invites,
  public.guest_sessions, public.outing_responses, public.quest_instances from public, anon, authenticated;
grant select on public.outings, public.outing_revisions, public.outing_responses, public.quest_instances to authenticated;
create policy host_outings on public.outings for select to authenticated using (host_id = (select auth.uid()));
create policy host_keys on public.quest_instances for select to authenticated using (host_id = (select auth.uid()));
create policy host_revisions on public.outing_revisions for select to authenticated
  using (exists (select from public.outings where id = outing_id and host_id = (select auth.uid())));
create policy host_replies on public.outing_responses for select to authenticated
  using (exists (select from public.outings where id = outing_id and host_id = (select auth.uid())));
