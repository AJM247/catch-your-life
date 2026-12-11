begin;
create or replace function public.stage1217_reports(q text default '', filter text default 'all', page_no integer default 1) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb; begin
perform public.stage8_require(array['super','moderator']);
if filter not in ('all','pending','resolved') then raise exception 'Invalid filter'; end if;
with matching as (select r.*,coalesce(s.resolved,false) resolved from public.reports r left join public.stage8_resolutions s on s.kind='profile' and s.id=r.id::text where (filter='all' or coalesce(s.resolved,false)=(filter='resolved')) and (coalesce(q,'')='' or strpos(lower(concat_ws(' ',r.id::text,r.reporter::text,r.reported::text,r.reason)),lower(left(q,200)))>0)), paged as (select * from matching order by id desc limit 20 offset (greatest(1,least(page_no,100000))-1)*20)
select jsonb_build_object('total',(select count(*) from matching),'rows',(select coalesce(jsonb_agg(to_jsonb(p) order by p.id desc),'[]'::jsonb) from paged p)) into result;
return result; end; $$;
revoke all on function public.stage1217_reports(text,text,integer) from public,anon;
grant execute on function public.stage1217_reports(text,text,integer) to authenticated;
commit;
