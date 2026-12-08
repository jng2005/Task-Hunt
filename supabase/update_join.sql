-- Run once in the Supabase SQL Editor (safe to run again). Joining again with the same name and team now signs you back in instead of creating a new person.
create or replace function public.join_game(p_role text, p_name text, p_team text, p_pin text, p_key text, p_code text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid(); fails int; nm text := left(trim(coalesce(p_name,'')), 20);
  norm text := lower(regexp_replace(coalesce(p_pin,''), '[^a-zA-Z0-9]', '', 'g'));
  o text; l text; j text; pc text; role_out text; owner_out boolean := false; granted boolean := false;
  tm text := p_team; k0 text; kk text;
begin
  if uid is null then return jsonb_build_object('ok', false, 'msg', 'Not signed in. Reload the page.'); end if;
  if nm = '' then return jsonb_build_object('ok', false, 'msg', 'Add your name.'); end if;
  select count(*) into fails from join_attempts where user_id = uid and ts > now() - interval '30 seconds' and not join_attempts.ok;
  if fails >= 5 then return jsonb_build_object('ok', false, 'msg', 'Too many tries. Wait 30 seconds.'); end if;
  select value into o  from secrets where name = 'owner_pin';
  select value into l  from secrets where name = 'leader_pin';
  select value into j  from secrets where name = 'judge_pin';
  select value into pc from secrets where name = 'player_code';
  if p_role = 'player' then
    if coalesce(pc,'') <> '' and lower(regexp_replace(coalesce(p_code,''), '[^a-zA-Z0-9]', '', 'g')) <> lower(regexp_replace(pc, '[^a-zA-Z0-9]', '', 'g')) then
      insert into join_attempts (user_id, ok) values (uid, false);
      return jsonb_build_object('ok', false, 'msg', 'That game code is not right.');
    end if;
    role_out := 'player'; granted := true;
    if exists (select 1 from records where coll = 'teams' and not deleted) and not exists (select 1 from records where coll = 'teams' and id = coalesce(p_team,'') and not deleted) then
      return jsonb_build_object('ok', false, 'msg', 'Pick your team.');
    end if;
  elsif p_role = 'leader' and norm <> '' and norm = lower(regexp_replace(o, '[^a-zA-Z0-9]', '', 'g')) then
    role_out := 'leader'; owner_out := true; granted := true; tm := null;
  elsif p_role = 'leader' and trim(coalesce(p_pin,'')) = l then
    role_out := 'leader'; granted := true; tm := null;
  elsif p_role = 'judge' and trim(coalesce(p_pin,'')) = j then
    role_out := 'judge'; granted := true; tm := null;
  end if;
  insert into join_attempts (user_id, ok) values (uid, granted);
  if not granted then return jsonb_build_object('ok', false, 'msg', 'That code is not right.'); end if;
  -- Signing in again is a sign-in, not a new person: keep this phone's old key, or take over the key of the same name on the same team
  kk := p_key;
  select key into k0 from members where user_id = uid and role = role_out;
  if k0 is null then
    select key into k0 from members where role = role_out and lower(name) = lower(nm) and coalesce(team_id,'') = coalesce(tm,'') and user_id <> uid order by created_at desc limit 1;
  end if;
  if k0 is not null and (role_out = 'player' or role_out = 'judge') then kk := k0; end if;
  insert into members (user_id, key, role, owner, name, team_id) values (uid, kk, role_out, owner_out, nm, tm)
    on conflict (user_id) do update set key = excluded.key, role = excluded.role, owner = excluded.owner, name = excluded.name, team_id = excluded.team_id;
  return jsonb_build_object('ok', true, 'role', role_out, 'owner', owner_out, 'name', nm, 'key', kk, 'teamId', tm);
end $$;
