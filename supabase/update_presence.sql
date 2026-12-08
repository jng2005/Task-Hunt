-- Run once in the Supabase SQL Editor (safe to run again). Lets phones send status reports and lets only the owner read everyone's.
create or replace function public.can_read(p_coll text, p_data jsonb) returns boolean language plpgsql stable security definer set search_path = public as $$
declare r text := my_role();
begin
  if r is null then return false; end if;
  return case p_coll
    when 'locs'       then r in ('leader','judge') or (coalesce(p_data->>'teamId','') <> 'leader' and (p_data->>'teamId' = my_team() or map_visible()))
    when 'help'       then r in ('leader','judge') or p_data->>'key' = my_key()
    when 'sfeed'      then r in ('leader','judge') or p_data->>'by' = my_key()   -- own rows only, so a phone can upsert what it wrote
    when 'huntsecret' then r = 'leader'
    when 'pres'       then my_owner() or p_data->>'key' = my_key()   -- phone status reports: the owner sees all, everyone else only their own
    else true end;
end $$;

create or replace function public.can_write(p_coll text, p_id text, p_data jsonb) returns boolean language plpgsql stable security definer set search_path = public as $$
declare r text := my_role(); t text := my_team(); k text := my_key();
begin
  if r is null then return false; end if;
  if my_owner() then return p_coll not in ('claims','checkins'); end if;   -- claims go through the claim_* functions only
  if r = 'player' then
    return case p_coll
      when 'subs'  then p_data->>'teamId' = t and coalesce(p_data->>'status','pending') in ('pending','rejected')   -- 'rejected' only for withdrawing a challenge request: see subs_guard
      when 'locs'  then p_id = k
      when 'help'  then p_data->>'key' = k
      when 'feed'  then true
      when 'sfeed' then true
      when 'bonus' then p_data->>'teamId' = t
      when 'tiers' then p_id = t
      when 'multT' then p_id = t
      when 'acks'  then split_part(p_id, ':', 2) = k
      when 'pres'  then p_id = k
      else false end;
  elsif r = 'judge' then
    return p_coll in ('subs','feed','sfeed','bonus','tiers','acks','settings','multT') or (p_coll in ('locs','pres') and p_id = k);
  else -- leader
    return p_coll in ('feed','sfeed','help','hunts','huntPos','tiers','acks','settings','bonus','multT') or (p_coll in ('locs','leaders','pres') and p_id = k);
  end if;
end $$;
