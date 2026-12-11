begin;
-- Apply after Stage 5. No changes to authentication or admin assignments.
create table public.stage6_reactions (sender uuid references auth.users on delete cascade, recipient uuid references auth.users on delete cascade, kind text not null check(kind in ('like','pass','super')), created_at timestamptz not null default now(), primary key(sender,recipient), check(sender<>recipient));
create table public.stage6_usage (user_id uuid references auth.users on delete cascade, day date, likes integer not null default 0, supers integer not null default 0, primary key(user_id,day));
create table public.stage6_matches (a uuid references auth.users on delete cascade,b uuid references auth.users on delete cascade, created_at timestamptz not null default now(), primary key(a,b),check(a<b));
create table public.stage6_notifications (id bigint generated always as identity primary key, owner uuid not null references auth.users on delete cascade, other uuid not null references auth.users on delete cascade, created_at timestamptz not null default now(), read_at timestamptz);
alter table public.stage6_reactions enable row level security;
alter table public.stage6_usage enable row level security;
alter table public.stage6_matches enable row level security;
alter table public.stage6_notifications enable row level security;
revoke all on public.stage6_reactions,public.stage6_usage,public.stage6_matches,public.stage6_notifications from anon,authenticated;
create index on public.stage6_reactions(recipient,kind);
create index on public.stage6_matches(b);
create index on public.stage6_notifications(owner,created_at desc);
create function public.stage6_premium() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.memberships where user_id=auth.uid() and plan='premium' and (expires_at is null or expires_at>now())) $$;
create function public.stage6_action(target uuid, operation text) returns boolean language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); lo uuid; hi uuid; oldkind text; premium boolean; d date:=(now() at time zone 'UTC')::date; u public.stage6_usage%rowtype; matched boolean:=false;
begin
if not public.stage4_adult() or target is null or target=me then raise exception 'Not permitted'; end if;
lo:=least(me,target); hi:=greatest(me,target);
-- Serialize all actions for the actor and then the pair. Distinct lock namespaces.
perform pg_advisory_xact_lock(61,hashtext(me::text));
perform pg_advisory_xact_lock(62,hashtext(lo::text||hi::text));
if operation='remove' then
 delete from public.stage6_matches where a=lo and b=hi;
 delete from public.stage6_reactions where (sender=me and recipient=target) or (sender=target and recipient=me);
 delete from public.stage6_notifications where (owner=me and other=target) or (owner=target and other=me);
 return false;
end if;
if not public.stage5_visible(target) or not exists(select 1 from public.profiles where id=me and discoverable) then raise exception 'Both profiles must be discoverable'; end if;
premium:=public.stage6_premium();
select kind into oldkind from public.stage6_reactions where sender=me and recipient=target;
if operation='undo' then
 if not premium or oldkind is distinct from 'pass' then raise exception 'Premium pass required'; end if;
 delete from public.stage6_reactions where sender=me and recipient=target; return false;
end if;
if operation is null or operation not in ('like','pass','super') then raise exception 'Invalid action'; end if;
if oldkind is not null then raise exception 'Already reacted'; end if;
if operation='super' and not premium then raise exception 'Premium required'; end if;
insert into public.stage6_usage(user_id,day) values(me,d) on conflict do nothing;
select * into u from public.stage6_usage where user_id=me and day=d for update;
if operation='like' and not premium and u.likes>=20 then raise exception 'Daily like limit reached'; end if;
if operation='super' and u.supers>=5 then raise exception 'Daily Super Like limit reached'; end if;
update public.stage6_usage set likes=likes+case when operation='like' then 1 else 0 end,supers=supers+case when operation='super' then 1 else 0 end where user_id=me and day=d;
insert into public.stage6_reactions(sender,recipient,kind) values(me,target,operation);
if operation in ('like','super') and exists(select 1 from public.stage6_reactions where sender=target and recipient=me and kind in ('like','super')) then
 insert into public.stage6_matches(a,b) values(lo,hi) on conflict do nothing;
 if found then insert into public.stage6_notifications(owner,other) values(me,target),(target,me); end if;
 matched:=true;
end if;
return matched;
end $$;
create function public.stage6_score(target uuid) returns integer language sql stable security definer set search_path='' as $$
select case when public.stage5_visible(target) then coalesce((select (case when p.goal=m.goal then 40 else 0 end + case when (m.partner='everyone' or m.partner=p.gender) and (p.partner='everyone' or p.partner=m.gender) then 20 else 0 end + case when extract(year from age(current_date,p.birth_date)) between m.age_min and m.age_max and extract(year from age(current_date,m.birth_date)) between p.age_min and p.age_max then 20 else 0 end + least(20,5*(select count(*)::int from (select distinct lower(trim(x)) t from regexp_split_to_table(coalesce(p.interests,''),',') x where trim(x)<>'') i join (select distinct lower(trim(x)) t from regexp_split_to_table(coalesce(m.interests,''),',') x where trim(x)<>'') j using(t)))) from public.profiles p cross join public.profiles m where p.id=target and m.id=auth.uid()),0) else null end $$;
create function public.stage6_list(mode text, page_no integer default 1) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb; me uuid:=auth.uid();
begin
if not public.stage4_adult() then raise exception 'Not permitted'; end if;
if mode='received' and not public.stage6_premium() then raise exception 'Premium required'; end if;
if mode is null or mode not in ('recommended','outgoing','received','matches','passes','notifications') then raise exception 'Invalid mode'; end if;
with candidates as (select p.id,p.display_name,extract(year from age(current_date,p.birth_date))::int age,p.city,p.country,p.goal,public.stage6_score(p.id) score,
(select path from public.member_photos where user_id=p.id and status='approved' order by slot limit 1) photo,
(select kind from public.stage6_reactions where sender=me and recipient=p.id) reaction,
(select max(created_at) from public.stage6_notifications where owner=me and other=p.id) notified,
exists(select 1 from public.stage6_notifications where owner=me and other=p.id and read_at is null) unread
from public.profiles p where public.stage5_visible(p.id) and (case mode
when 'recommended' then not exists(select 1 from public.stage6_reactions where sender=me and recipient=p.id)
when 'outgoing' then exists(select 1 from public.stage6_reactions where sender=me and recipient=p.id and kind in ('like','super'))
when 'received' then exists(select 1 from public.stage6_reactions where sender=p.id and recipient=me and kind in ('like','super'))
when 'passes' then exists(select 1 from public.stage6_reactions where sender=me and recipient=p.id and kind='pass')
when 'matches' then exists(select 1 from public.stage6_matches where a=least(me,p.id) and b=greatest(me,p.id))
when 'notifications' then exists(select 1 from public.stage6_notifications where owner=me and other=p.id) else false end)),
paged as (select * from candidates order by case when mode='notifications' then notified end desc nulls last,score desc,id limit 20 offset ((greatest(1,least(coalesce(page_no,1),100000))-1)*20))
select jsonb_build_object('total',(select count(*) from candidates),'members',coalesce((select jsonb_agg(to_jsonb(paged)) from paged),'[]'::jsonb)) into result;
return result;
end $$;
create function public.stage6_read() returns void language plpgsql security definer set search_path='' as $$ begin if not public.stage4_adult() then raise exception 'Not permitted'; end if; update public.stage6_notifications set read_at=now() where owner=auth.uid() and read_at is null; end $$;
create function public.stage6_admin() returns jsonb language plpgsql stable security definer set search_path='' as $$ begin if not public.stage4_adult() or not exists(select 1 from public.admins where user_id=auth.uid()) then raise exception 'Not permitted'; end if; return jsonb_build_object('likes',(select count(*) from public.stage6_reactions where kind='like'),'passes',(select count(*) from public.stage6_reactions where kind='pass'),'super_likes',(select count(*) from public.stage6_reactions where kind='super'),'matches',(select count(*) from public.stage6_matches),'notifications',(select count(*) from public.stage6_notifications)); end $$;
-- Clear relationships on block, including blocks created outside the UI.
create function public.stage6_on_block() returns trigger language plpgsql security definer set search_path='' as $$ begin
perform pg_advisory_xact_lock(62,hashtext(least(new.blocker,new.blocked)::text||greatest(new.blocker,new.blocked)::text));
delete from public.stage6_matches where a=least(new.blocker,new.blocked) and b=greatest(new.blocker,new.blocked);
delete from public.stage6_reactions where (sender=new.blocker and recipient=new.blocked) or (sender=new.blocked and recipient=new.blocker);
delete from public.stage6_notifications where (owner=new.blocker and other=new.blocked) or (owner=new.blocked and other=new.blocker); return new; end $$;
create trigger stage6_block_cleanup after insert on public.blocks for each row execute function public.stage6_on_block();
revoke all on function public.stage6_premium(),public.stage6_action(uuid,text),public.stage6_score(uuid),public.stage6_list(text,integer),public.stage6_read(),public.stage6_admin(),public.stage6_on_block() from public,anon,authenticated;
grant execute on function public.stage6_premium(),public.stage6_action(uuid,text),public.stage6_score(uuid),public.stage6_list(text,integer),public.stage6_read(),public.stage6_admin() to authenticated;
commit;
