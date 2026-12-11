begin;
-- Apply only after Stage 4. Existing authentication trigger is untouched.
create or replace function public.stage5_visible(target uuid) returns boolean language sql stable security definer set search_path='' as $$
 select public.stage4_adult() and target <> auth.uid() and exists(select 1 from public.profiles p where p.id=target and p.discoverable and p.birth_date between (current_date-interval '120 years')::date and (current_date-interval '18 years')::date and p.consent_at is not null and p.gender is not null and p.goal is not null) and not exists(select 1 from public.blocks b where (b.blocker=auth.uid() and b.blocked=target) or (b.blocked=auth.uid() and b.blocker=target));
$$;
revoke all on function public.stage5_visible(uuid) from public,anon;
grant execute on function public.stage5_visible(uuid) to authenticated;
create or replace function public.stage5_photo_visible(object_path text) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.member_photos m where m.path=object_path and m.status='approved' and public.stage5_visible(m.user_id)) $$;
revoke all on function public.stage5_photo_visible(text) from public,anon;
grant execute on function public.stage5_photo_visible(text) to authenticated;
create policy stage5_approved_storage on storage.objects for select to authenticated using(bucket_id='member-photos' and public.stage5_photo_visible(name));
-- Return only explicitly selected dating fields, never raw birth dates or email.
create or replace function public.stage5_discover(filters jsonb default '{}'::jsonb, page_no integer default 1, target uuid default null) returns jsonb language sql stable security definer set search_path='' as $$
with candidates as (select p.id,p.display_name,extract(year from age(current_date,p.birth_date))::int as age,p.gender,p.country,p.city,p.goal,p.bio,p.education,p.profession,p.lifestyle,p.interests,p.height_cm,p.body_type,p.created_at,
 coalesce((select jsonb_agg(m.path order by m.slot) from public.member_photos m where m.user_id=p.id and m.status='approved'),'[]'::jsonb) as photos,
 (select count(*) from (select distinct lower(trim(x)) as token from regexp_split_to_table(coalesce(p.interests,''),',') x where trim(x) <> '') a join (select distinct lower(trim(x)) as token from public.profiles me cross join lateral regexp_split_to_table(coalesce(me.interests,''),',') x where me.id=auth.uid() and trim(x) <> '') b using(token)) as shared
 from public.profiles p where public.stage5_visible(p.id) and (target is null or p.id=target)),
 filtered as (select * from candidates c where (target is not null or (
 c.display_name ilike '%'||coalesce(filters->>'q','')||'%' and (coalesce(filters->>'gender','')='' or c.gender=filters->>'gender') and c.age between coalesce(nullif(filters->>'min','')::int,18) and coalesce(nullif(filters->>'max','')::int,120)
 and coalesce(c.country,'') ilike '%'||coalesce(filters->>'country','')||'%' and coalesce(c.city,'') ilike '%'||coalesce(filters->>'city','')||'%' and (coalesce(filters->>'goal','')='' or c.goal=filters->>'goal')
 and coalesce(c.education,'') ilike '%'||coalesce(filters->>'education','')||'%' and coalesce(c.profession,'') ilike '%'||coalesce(filters->>'profession','')||'%' and coalesce(c.lifestyle,'') ilike '%'||coalesce(filters->>'lifestyle','')||'%' and coalesce(c.interests,'') ilike '%'||coalesce(filters->>'interests','')||'%' and (coalesce(filters->>'photo','')<>'1' or jsonb_array_length(c.photos)>0)))),
 paged as (select * from filtered order by case when filters->>'sort'='shared' then shared end desc nulls last, case when filters->>'sort'='oldest' then created_at end asc nulls last,created_at desc,id limit 20 offset ((greatest(1,least(coalesce(page_no,1),100000))-1)*20))
select jsonb_build_object('total',(select count(*) from filtered),'members',coalesce((select jsonb_agg(to_jsonb(paged)-'created_at') from paged),'[]'::jsonb)); $$;
revoke all on function public.stage5_discover(jsonb,integer,uuid) from public,anon;
grant execute on function public.stage5_discover(jsonb,integer,uuid) to authenticated;
create or replace function public.stage5_safety(target uuid, operation text, explanation text default '') returns void language plpgsql security definer set search_path='' as $$ begin
 if not public.stage4_adult() or target is null or target=auth.uid() then raise exception 'Not permitted'; end if;
 if operation='unblock' then delete from public.blocks where blocker=auth.uid() and blocked=target; return; end if;
 if not public.stage5_visible(target) then raise exception 'Member unavailable'; end if;
 if operation='block' then insert into public.blocks(blocker,blocked) values(auth.uid(),target) on conflict do nothing;
 elsif operation='report' and char_length(trim(explanation)) between 1 and 2000 then insert into public.reports(reporter,reported,reason) values(auth.uid(),target,trim(explanation));
 else raise exception 'Invalid action'; end if; end $$;
revoke all on function public.stage5_safety(uuid,text,text) from public,anon;
grant execute on function public.stage5_safety(uuid,text,text) to authenticated;
create policy stage5_own_blocks on public.blocks for select to authenticated using(blocker=auth.uid());
create policy stage5_admin_reports on public.reports for select to authenticated using(public.stage4_adult() and exists(select 1 from public.admins where user_id=auth.uid()));
grant select on public.blocks,public.reports to authenticated;
commit;
