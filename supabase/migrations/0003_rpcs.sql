-- RPCs: create_crew(name) and join_crew(invite_code)
create or replace function private.gen_invite_code()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text;
  i int;
begin
  loop
    code := '';
    for i in 1..6 loop
      code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from public.crews where invite_code = code);
  end loop;
  return code;
end;
$$;
revoke execute on function private.gen_invite_code() from public, anon, authenticated;

create or replace function public.create_crew(p_name text)
returns public.crews
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  new_crew public.crews;
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  if p_name is null or char_length(trim(p_name)) = 0 then
    raise exception 'crew name required' using errcode = '22023';
  end if;

  insert into public.profiles (id) values (uid) on conflict (id) do nothing;

  insert into public.crews (name, invite_code, host_id)
  values (trim(p_name), private.gen_invite_code(), uid)
  returning * into new_crew;

  insert into public.crew_members (crew_id, user_id, role)
  values (new_crew.id, uid, 'host');

  return new_crew;
end;
$$;

create or replace function public.join_crew(p_invite_code text)
returns public.crews
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  target public.crews;
begin
  if uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  select * into target from public.crews
  where invite_code = upper(trim(p_invite_code));
  if not found then
    raise exception 'invalid invite code' using errcode = 'P0002';
  end if;

  insert into public.profiles (id) values (uid) on conflict (id) do nothing;

  insert into public.crew_members (crew_id, user_id, role)
  values (target.id, uid, 'member')
  on conflict (crew_id, user_id) do nothing;

  return target;
end;
$$;

revoke execute on function public.create_crew(text) from public, anon;
revoke execute on function public.join_crew(text) from public, anon;
grant execute on function public.create_crew(text) to authenticated;
grant execute on function public.join_crew(text) to authenticated;
