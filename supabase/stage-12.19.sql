begin;
create or replace function public.stage6_admin() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
perform public.stage8_require(array['super','moderator']);
return jsonb_build_object('likes',(select count(*) from public.stage6_reactions where kind='like'),'passes',(select count(*) from public.stage6_reactions where kind='pass'),'super_likes',(select count(*) from public.stage6_reactions where kind='super'),'matches',(select count(*) from public.stage6_matches),'notifications',(select count(*) from public.stage6_notifications),'recent_matches',(select count(*) from public.stage6_matches where created_at>=now()-interval '7 days'));
end $$;
revoke all on function public.stage6_admin() from public,anon;
grant execute on function public.stage6_admin() to authenticated;
commit;
