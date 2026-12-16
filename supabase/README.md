# Plotwist Supabase backend

The schema through 0007 is live. The project had no Supabase migration ledger at rollout. Check the actual schema before running any CLI migration push. Migration 0006 supersedes the original write policies for host authority and ballot validity. It restricts session, pick and visit writes to the host. Members can insert or update their own ballots only for shown picks in the same voting session.

| | |
|---|---|
| Org | Plotwist (free), slug xfybsxkxhuiframbnspu |
| Project | plotwist, ref jrecbwewnacuuucqeysw, eu-central-1, Nano |
| Region | eu-central-1 (Frankfurt) |
| Cost | $0 (Free plan) |
| Project URL | https://jrecbwewnacuuucqeysw.supabase.co |
| Publishable / anon key | sb_publishable_7E8Qqy0HUAZzp6bfqRXz0Q_1FLqF6r4 (public by design, safe in the app) |

The service_role key is never stored here or in the app.

## Migrations (apply in order)

1. migrations/0001_schema.sql: tables, indexes, and a profile auto-create trigger on auth.users
2. migrations/0002_rls.sql: RLS on every table, plus private.is_crew_member, is_session_member, shares_crew_with helpers
3. migrations/0003_rpcs.sql: create_crew(p_name) and join_crew(p_invite_code), both SECURITY DEFINER
4. migrations/0004_realtime.sql: realtime on crew_members, sessions, votes
5. migrations/0005_seed_quests.sql: 24 generic quests, 3 per wheel category

6. migrations/0006_host_authority.sql already matched the live policies and approval function at the invite rollout.
7. migrations/0007_outings.sql was applied in one transaction on 2026-12-16. Six tables use RLS. Host reads are scoped by user ID. The [invite API](../web/README.md) mediates writes and guest access.

## Tables

- **profiles**: id (= auth.users.id), display_name, avatar_url, created_at
- **crews**: id, name, invite_code (unique, 6 chars, no 0/O/1/I), host_id, created_at
- **crew_members**: crew_id + user_id (PK), role host|member, is_ready, lat, lon, city, country, location_updated_at, joined_at
- **sessions**: id, crew_id, status (lobby, spinning, voting, locked, completed, cancelled), origin_lat, origin_lon, origin_mode (midpoint|host), spins_left (default 3), chosen_category, created_by, created_at
- **picks**: id, session_id, name, category, lat, lon, distance_m, rank, shown_at
- **votes**: id, session_id, pick_id, user_id, vote like|dislike, one vote per user per pick
- **visits**: id, crew_id, session_id, place_name, lat, lon, place_key, category, visited_at. place_key is computed by the client as lower(name)|lat to 4 decimals|lon to 4 decimals, and feeds the 30-day "skip places you've been" rule
- **quests**: id, category (coffee, bowling, nature, food, cinema, pool, beach, arcade), title, description, xp, difficulty
- **quest_completions**: id, quest_id, user_id, crew_id, session_id, xp_awarded, completed_at

## Access rules

- A signed-in user (anonymous counts) can only read crews, members, sessions, picks, votes, visits and completions for crews they belong to.
- Crews and memberships are created only through the RPCs. No direct inserts.
- Members can update only their own is_ready and location columns, enforced with column grants. Role can't be self-promoted.
- The host can rename or delete the crew and remove members. Anyone can leave.
- Votes and completions can only be written as yourself.
- quests is a read-only catalog. The anon role (not signed in) has no table access.

## RPCs

```swift
let crew: Crew = try await supabase.rpc("create_crew", params: ["p_name": "Friday Crew"]).execute().value
let joined: Crew = try await supabase.rpc("join_crew", params: ["p_invite_code": "K7QX2M"]).execute().value
```

Both return the crews row. join_crew is idempotent and errors with "invalid invite code" for unknown codes.

## Realtime

Subscribe to crew_members (ready-up lobby), sessions (spin and status), and votes (live tally), filtered by crew_id or session_id. RLS applies to realtime too.

## Auth

- v1: anonymous sign-ins (supabase.auth.signInAnonymously()), enabled in Dashboard > Authentication > Sign In / Providers if the connector can't toggle it. A profile row is auto-created.
- Later, Sign in with Apple needs an Apple Services ID, a Sign in with Apple key (.p8), the Team ID and Key ID entered in the Supabase Apple provider, the "Sign in with Apple" capability in Xcode, and linkIdentity to upgrade anonymous users without losing their crews.

## Advisors

Applied Dec 14, 2026 via dashboard SQL editor (all 5 migrations, 9 tables, 24 quests). Anonymous sign-ins ON.
Security advisor: 0 errors, 12 warnings: SECURITY DEFINER create_crew/join_crew callable by signed-in users (intended, they are the only write path for crews), and anonymous-access notices on each table (expected with guest sign-in, RLS still applies).
Performance advisor: 0 warnings, 15 unused-index notes (empty DB).

## iOS crew protocol

The first spin creates a session. The newest session by created_at is authoritative.
Each spin reserves 1,000 ranks starting at 1000, 2000 or 3000. The host draws from
the nearest five remaining candidates repeatedly and saves that order in one batch.
Only shown picks have a shown_at time. The highest shown rank in the current spin
is the active pick. A voting session update publishes the draw after the batch.
On majority rejection, the host reveals the next rank and touches the session to
notify subscribers. Alternatives cost no spins. A completed tie or exhausted draw
returns to lobby or ends the last spin. The host calls commit_destination(p_session_id, p_pick_id) to lock a voting session
and record its visit in one transaction under RLS. Only a missing RPC triggers
the pre-0006 fallback. It locks the session first, then writes the visit using
the pick UUID. If that second request fails, the session can remain locked
without a visit. Starting over creates a new lobby.

Readiness shares a single coordinate with the crew. Toggling it off clears the
coordinate. Guests can leave. Deleting a crew as host cascades to its history.
The SDK persists anonymous credentials in Keychain. Only the active crew ID and
display name are cached in defaults alongside local place history.
