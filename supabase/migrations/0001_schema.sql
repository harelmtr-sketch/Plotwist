-- Plotwist v1 schema
create extension if not exists pgcrypto with schema extensions;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table public.crews (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  invite_code text not null unique check (invite_code ~ '^[A-Z0-9]{6}$'),
  host_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
create index crews_host_id_idx on public.crews(host_id);

create table public.crew_members (
  crew_id uuid not null references public.crews(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('host','member')),
  is_ready boolean not null default false,
  lat double precision check (lat between -90 and 90),
  lon double precision check (lon between -180 and 180),
  city text,
  country text,
  location_updated_at timestamptz,
  joined_at timestamptz not null default now(),
  primary key (crew_id, user_id)
);
create index crew_members_user_id_idx on public.crew_members(user_id);

create table public.sessions (
  id uuid primary key default gen_random_uuid(),
  crew_id uuid not null references public.crews(id) on delete cascade,
  status text not null default 'lobby'
    check (status in ('lobby','spinning','voting','locked','completed','cancelled')),
  origin_lat double precision,
  origin_lon double precision,
  origin_mode text check (origin_mode in ('midpoint','host')),
  spins_left int not null default 3 check (spins_left between 0 and 3),
  chosen_category text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index sessions_crew_id_idx on public.sessions(crew_id);
create index sessions_created_by_idx on public.sessions(created_by);

create table public.picks (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.sessions(id) on delete cascade,
  name text not null,
  category text not null,
  lat double precision not null,
  lon double precision not null,
  distance_m int,
  rank int not null default 0,
  shown_at timestamptz,
  created_at timestamptz not null default now()
);
create index picks_session_id_idx on public.picks(session_id);

create table public.votes (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.sessions(id) on delete cascade,
  pick_id uuid not null references public.picks(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  vote text not null check (vote in ('like','dislike')),
  created_at timestamptz not null default now(),
  unique (pick_id, user_id)
);
create index votes_session_id_idx on public.votes(session_id);
create index votes_user_id_idx on public.votes(user_id);

-- place_key is computed by the client: lower(name) || '|' || round(lat,4) || '|' || round(lon,4)
create table public.visits (
  id uuid primary key default gen_random_uuid(),
  crew_id uuid not null references public.crews(id) on delete cascade,
  session_id uuid references public.sessions(id) on delete set null,
  place_name text not null,
  lat double precision not null,
  lon double precision not null,
  place_key text not null,
  category text,
  visited_at timestamptz not null default now()
);
create index visits_crew_id_visited_at_idx on public.visits(crew_id, visited_at desc);
create index visits_crew_place_key_idx on public.visits(crew_id, place_key);
create index visits_session_id_idx on public.visits(session_id);

create table public.quests (
  id uuid primary key default gen_random_uuid(),
  category text not null
    check (category in ('coffee','bowling','nature','food','cinema','pool','beach','arcade')),
  title text not null,
  description text not null,
  xp int not null default 20 check (xp > 0),
  difficulty text not null default 'easy' check (difficulty in ('easy','medium','hard')),
  created_at timestamptz not null default now(),
  unique (category, title)
);
create index quests_category_idx on public.quests(category);

create table public.quest_completions (
  id uuid primary key default gen_random_uuid(),
  quest_id uuid not null references public.quests(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  crew_id uuid not null references public.crews(id) on delete cascade,
  session_id uuid references public.sessions(id) on delete set null,
  xp_awarded int not null default 0,
  completed_at timestamptz not null default now(),
  unique (quest_id, user_id, session_id)
);
create index quest_completions_user_id_idx on public.quest_completions(user_id);
create index quest_completions_crew_id_idx on public.quest_completions(crew_id);
create index quest_completions_quest_id_idx on public.quest_completions(quest_id);
create index quest_completions_session_id_idx on public.quest_completions(session_id);

-- Auto-create a profile for every new auth user (anonymous included)
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name', 'Player'))
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
