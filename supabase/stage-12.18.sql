begin;
create or replace function public.stage1218_messages(q text default '', page_no integer default 1) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb; begin
perform public.stage8_require(array['super','moderator']);
with matching as (select id,reporter,message_id,evidence,reason,created_at from public.stage7_reports where coalesce(q,'')='' or strpos(lower(concat_ws(' ',id::text,reporter::text,message_id::text,reason)),lower(left(q,200)))>0), paged as (select * from matching order by created_at desc nulls last,id desc limit 20 offset (greatest(1,least(coalesce(page_no,1),100000))-1)*20)
select jsonb_build_object('messages',(select count(*) from public.stage7_messages),'reports',(select count(*) from public.stage7_reports),'total',(select count(*) from matching),'rows',(select coalesce(jsonb_agg(to_jsonb(p) order by p.created_at desc nulls last,p.id desc),'[]'::jsonb) from paged p)) into result;
return result; end; $$;
revoke all on function public.stage1218_messages(text,integer) from public,anon;
grant execute on function public.stage1218_messages(text,integer) to authenticated;
commit;
