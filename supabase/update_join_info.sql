-- Makes the Join page show the live team names (so a rename shows up for people who haven't joined yet).
-- Paste into Supabase > SQL Editor > Run once. Safe to run again.
create or replace function public.join_info() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'needs_code', coalesce((select value <> '' from public.secrets where name = 'player_code'), false),
    'teams', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', data->>'name') order by coalesce((data->>'_i')::int, 99), id)
                       from public.records where coll = 'teams' and not deleted), '[]'::jsonb))
$$;
grant execute on function public.join_info() to anon, authenticated;
