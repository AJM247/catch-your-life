begin;
create table public.stage8_roles(user_id uuid primary key references public.admins(user_id) on delete cascade, role text not null check(role in ('super','moderator','support')));
insert into public.stage8_roles select user_id,'super' from public.admins;
create table public.stage8_status(user_id uuid primary key references auth.users on delete cascade,status text not null check(status in ('active','suspended','banned')));
create table public.stage8_audit(id bigint generated always as identity primary key,actor uuid, action text not null, target text, created_at timestamptz default now());
create table public.stage8_resolutions(kind text,id text, resolved boolean not null, primary key(kind,id));
create table public.stage8_settings(id integer primary key check(id=1),site_name text not null default 'Catch Your Life',tagline text not null default 'Real people. Real connections.',logo text, favicon text);
insert into public.stage8_settings(id) values(1);
alter table public.stage8_roles enable row level security;
alter table public.stage8_status enable row level security;
alter table public.stage8_audit enable row level security;
alter table public.stage8_resolutions enable row level security;
alter table public.stage8_settings enable row level security;
revoke all on public.stage8_roles,public.stage8_status,public.stage8_audit,public.stage8_resolutions,public.stage8_settings from anon,authenticated;
create function public.stage8_role() returns text language sql stable security definer set search_path='' as $$ select coalesce((select role from public.stage8_roles where user_id=auth.uid()),(select 'super' from public.admins where user_id=auth.uid())) $$;
create function public.stage8_active(target uuid) returns boolean language sql stable security definer set search_path='' as $$ select not exists(select 1 from public.stage8_status where user_id=target and status<>'active') $$;
create or replace function public.stage4_adult() returns boolean language sql stable security definer set search_path='' as $$ select public.stage8_active(auth.uid()) and exists(select 1 from public.profiles where id=auth.uid() and birth_date between (current_date-interval '120 years')::date and (current_date-interval '18 years')::date and consent_at is not null and gender is not null and goal is not null) $$;
create or replace function public.stage5_visible(target uuid) returns boolean language sql stable security definer set search_path='' as $$ select public.stage4_adult() and public.stage8_active(target) and target<>auth.uid() and exists(select 1 from public.profiles p where p.id=target and p.discoverable and p.birth_date between (current_date-interval '120 years')::date and (current_date-interval '18 years')::date and p.consent_at is not null and p.gender is not null and p.goal is not null) and not exists(select 1 from public.blocks b where (b.blocker=auth.uid() and b.blocked=target) or (b.blocked=auth.uid() and b.blocker=target)) $$;
create function public.stage8_require(roles text[]) returns void language plpgsql stable security definer set search_path='' as $$ begin if not coalesce(public.stage8_role()=any(roles),false) or not public.stage8_active(auth.uid()) then raise exception 'Access denied'; end if; end $$;
create function public.stage8_data(section text,q text default '',filter text default '',page_no integer default 1) returns jsonb language plpgsql stable security definer set search_path='' as $$ declare result jsonb; offst bigint:=greatest(0,least(page_no,100000)-1)*20; begin
perform public.stage8_require(array['super','moderator','support']);
if section='dashboard' then return jsonb_build_object('members',(select count(*) from public.profiles),'premium',(select count(*) from public.memberships where plan='premium' and (expires_at is null or expires_at>now())),'matches',(select count(*) from public.stage6_matches),'messages',(select count(*) from public.stage7_messages),'pending_photos',(select count(*) from public.member_photos where status='pending'),'reports',(select count(*) from public.reports),'new_members_7d',(select count(*) from public.profiles where created_at>now()-interval '7 days'));
elsif section='members' then
with base as (select p.id,p.display_name,p.country,p.city,p.created_at,coalesce(st.status,'active') status,coalesce(m.plan,'free') plan,m.expires_at from public.profiles p left join public.stage8_status st on st.user_id=p.id left join public.memberships m on m.user_id=p.id where (p.display_name ilike '%'||q||'%' or p.id::text=q) and (filter='' or filter=coalesce(st.status,'active') or filter=coalesce(m.plan,'free')))
select jsonb_build_object('total',(select count(*) from base),'rows',coalesce((select jsonb_agg(to_jsonb(t)) from (select * from base order by created_at desc,id limit 20 offset offst) t),'[]'::jsonb)) into result;
elsif section='settings' then perform public.stage8_require(array['super']); return (select to_jsonb(s) from public.stage8_settings s where id=1);
elsif section='roles' then perform public.stage8_require(array['super']); return jsonb_build_object('rows',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from (select a.user_id,p.display_name,coalesce(r.role,'super') role from public.admins a left join public.stage8_roles r using(user_id) left join public.profiles p on p.id=a.user_id) t));
elsif section='logs' then perform public.stage8_require(array['super']); return jsonb_build_object('rows',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from (select * from public.stage8_audit order by id desc limit 20 offset offst) t),'total',(select count(*) from public.stage8_audit));
elsif section='reports' then perform public.stage8_require(array['super','moderator']); return jsonb_build_object('rows',(select coalesce(jsonb_agg(to_jsonb(t)),'[]') from (select r.*,coalesce(s.resolved,false) resolved from public.reports r left join public.stage8_resolutions s on s.kind='profile' and s.id=r.id::text order by r.id desc limit 20 offset offst) t),'total',(select count(*) from public.reports));
else raise exception 'Invalid section'; end if; return result; end $$;
create function public.stage8_mutate(op text,targets uuid[],payload jsonb default '{}') returns void language plpgsql security definer set search_path='' as $$ declare t uuid; v text:=payload->>'value'; begin
perform public.stage8_require(array['super']);
if op='settings' then update public.stage8_settings set site_name=left(coalesce(payload->>'site_name','Catch Your Life'),80),tagline=left(coalesce(payload->>'tagline',''),200) where id=1;
elsif op='branding' then if v not in ('logo','favicon') or not exists(select 1 from storage.objects where bucket_id='site-branding' and name=payload->>'path') then raise exception 'Invalid branding'; end if; update public.stage8_settings set logo=case when v='logo' then payload->>'path' else logo end,favicon=case when v='favicon' then payload->>'path' else favicon end where id=1;
elsif op='resolve' then insert into public.stage8_resolutions values('profile',payload->>'id',true) on conflict(kind,id) do update set resolved=true;
else
if coalesce(cardinality(targets),0) not between 1 and 20 then raise exception 'Select 1 to 20 members'; end if;
foreach t in array targets loop
if op='status' and v in ('active','suspended','banned') then if exists(select 1 from public.admins where user_id=t) then raise exception 'Administrator protected'; end if; insert into public.stage8_status values(t,v) on conflict(user_id) do update set status=excluded.status;
elsif op='membership' and v in ('free','premium') then insert into public.memberships(user_id,plan,expires_at) values(t,v,case when v='premium' then (payload->>'expires')::timestamptz else null end) on conflict(user_id) do update set plan=excluded.plan,expires_at=excluded.expires_at;
elsif op='role' and v in ('super','moderator','support') then if t=auth.uid() then raise exception 'Cannot change own role'; end if; insert into public.admins(user_id) values(t) on conflict do nothing; insert into public.stage8_roles values(t,v) on conflict(user_id) do update set role=excluded.role;
else raise exception 'Invalid action'; end if;
insert into public.stage8_audit(actor,action,target) values(auth.uid(),op||':'||v,t::text);
end loop; return; end if;
insert into public.stage8_audit(actor,action,target) values(auth.uid(),op,coalesce(payload->>'id',v)); end $$;
create function public.stage8_branding() returns jsonb language sql stable security definer set search_path='' as $$ select to_jsonb(s) from public.stage8_settings s where id=1 $$;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('site-branding','site-branding',true,2097152,array['image/png','image/jpeg','image/webp']);
create policy stage8_brand_upload on storage.objects for insert to authenticated with check(bucket_id='site-branding' and public.stage8_role()='super');
-- Replace legacy admin authorization checks with role checks, including direct RLS access.
do $$ declare f record; definition text; begin for f in select oid from pg_proc where pronamespace='public'::regnamespace and proname in ('stage6_admin','stage7_admin') loop definition:=pg_get_functiondef(f.oid); definition:=replace(definition,'exists(select 1 from public.admins where user_id=auth.uid())','coalesce(public.stage8_role() in (''super'',''moderator''),false)'); execute definition; end loop; end $$;
drop policy stage4_photo_moderate on public.member_photos;
create policy stage4_photo_moderate on public.member_photos for update to authenticated using(public.stage4_adult() and public.stage8_role() in ('super','moderator')) with check(public.stage4_adult() and public.stage8_role() in ('super','moderator'));
drop policy stage5_admin_reports on public.reports;
create policy stage5_admin_reports on public.reports for select to authenticated using(public.stage4_adult() and public.stage8_role() in ('super','moderator'));
drop policy stage4_photo_read on public.member_photos;
create policy stage4_photo_read on public.member_photos for select to authenticated using(public.stage4_adult() and (user_id=auth.uid() or public.stage8_role() in ('super','moderator')));
drop policy stage4_storage_read on storage.objects;
create policy stage4_storage_read on storage.objects for select to authenticated using(bucket_id='member-photos' and public.stage4_adult() and ((storage.foldername(name))[1]=auth.uid()::text or public.stage8_role() in ('super','moderator')));
revoke all on function public.stage8_role(),public.stage8_active(uuid),public.stage8_require(text[]),public.stage8_data(text,text,text,integer),public.stage8_mutate(text,uuid[],jsonb),public.stage8_branding() from public,anon;
grant execute on function public.stage8_role(),public.stage8_active(uuid),public.stage8_data(text,text,text,integer),public.stage8_mutate(text,uuid[],jsonb) to authenticated;
grant execute on function public.stage8_branding() to anon,authenticated;
create function public.stage8_photo_audit() returns trigger language plpgsql security definer set search_path='' as $$ begin if old.status is distinct from new.status then insert into public.stage8_audit(actor,action,target) values(auth.uid(),'photo:'||new.status,new.user_id::text||'/'||new.slot::text); end if; return new; end $$;
create trigger stage8_photo_audit after update of status on public.member_photos for each row execute function public.stage8_photo_audit();
revoke all on function public.stage8_photo_audit() from public,anon,authenticated;
commit;
