-- Adds the owner's "Reset whole game" button. Paste into Supabase > SQL Editor > Run once.
-- Owner only. Empties all game data and removes every member except the owner who pressed it.
-- Sign-in codes (the secrets table) are not touched. Photos/videos in Storage are not touched.
create or replace function public.reset_game() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not public.my_owner() then return jsonb_build_object('ok', false); end if;
  delete from public.records where true;
  delete from public.join_attempts where true;
  delete from public.members where user_id <> auth.uid();
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.reset_game() from public, anon;
grant execute on function public.reset_game() to authenticated;
