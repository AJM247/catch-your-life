begin;
create table public.stage7_messages(id uuid primary key default gen_random_uuid(), sender uuid not null references auth.users on delete cascade, recipient uuid not null references auth.users on delete cascade, body text not null default '' check(char_length(body)<=2000), photo text, created_at timestamptz not null default now(), read_at timestamptz, check(sender<>recipient), check(body<>'' or photo is not null));
create table public.stage7_state(owner uuid references auth.users on delete cascade, peer uuid references auth.users on delete cascade, archived boolean not null default false, muted boolean not null default false, typing_until timestamptz, seen_at timestamptz, primary key(owner,peer));
create table public.stage7_reports(id uuid primary key default gen_random_uuid(), reporter uuid not null references auth.users on delete cascade, message_id uuid references public.stage7_messages on delete set null, evidence text not null, reason text not null, created_at timestamptz default now());
create index on public.stage7_messages(sender,recipient,created_at desc);
create index on public.stage7_messages(recipient,sender,created_at desc);
create function public.stage7_allowed(peer uuid) returns boolean language sql stable security definer set search_path='' as $$ select coalesce(public.stage5_visible(peer) and exists(select 1 from public.profiles where id=auth.uid() and discoverable) and exists(select 1 from public.stage6_matches where a=least(auth.uid(),peer) and b=greatest(auth.uid(),peer)),false) $$;
alter table public.stage7_messages enable row level security;
alter table public.stage7_state enable row level security;
alter table public.stage7_reports enable row level security;
revoke all on public.stage7_messages,public.stage7_state,public.stage7_reports from anon,authenticated;
-- No direct message reads: RPC redacts read receipts for free members.
create table public.stage7_events(owner uuid references auth.users on delete cascade, peer uuid references auth.users on delete cascade, changed_at timestamptz not null default now(), primary key(owner,peer));
alter table public.stage7_events enable row level security;
revoke all on public.stage7_events from anon,authenticated;
grant select on public.stage7_events to authenticated;
create policy stage7_events_own on public.stage7_events for select to authenticated using(owner=auth.uid() and public.stage7_allowed(peer));
create function public.stage7_signal(a uuid,b uuid) returns void language sql security definer set search_path='' as $$ insert into public.stage7_events(owner,peer) values(a,b),(b,a) on conflict(owner,peer) do update set changed_at=clock_timestamp() $$;
create function public.stage7_send(peer uuid, content text, attachment text default null) returns uuid language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); result uuid;
begin
perform pg_advisory_xact_lock(62,hashtext(least(me,peer)::text||greatest(me,peer)::text));
if not public.stage7_allowed(peer) then raise exception 'Conversation unavailable'; end if;
perform pg_advisory_xact_lock(71,hashtext(me::text));
if (select count(*) from public.stage7_messages where sender=me and created_at>now()-interval '1 minute')>=30 then raise exception 'Please slow down'; end if;
if attachment is not null and (not public.stage6_premium() or split_part(attachment,'/',1)<>me::text or split_part(attachment,'/',2)<>peer::text or not exists(select 1 from storage.objects where bucket_id='chat-photos' and name=attachment) or exists(select 1 from public.stage7_messages where photo=attachment)) then raise exception 'Attachment not allowed'; end if;
insert into public.stage7_messages(sender,recipient,body,photo) values(me,peer,trim(coalesce(content,'')),attachment) returning id into result;
perform public.stage7_signal(me,peer); return result;
end $$;
create function public.stage7_inbox(archived_only boolean default false) returns jsonb language sql stable security definer set search_path='' as $$
select coalesce(jsonb_agg(to_jsonb(q) order by q.last_at desc nulls last),'[]'::jsonb) from (select p.id,p.display_name,coalesce(s.muted,false) muted,coalesce(s.archived,false) archived,l.body last_body,l.photo is not null last_photo,l.created_at last_at,(select count(*) from public.stage7_messages m where m.sender=p.id and m.recipient=auth.uid() and m.read_at is null) unread from public.profiles p left join public.stage7_state s on s.owner=auth.uid() and s.peer=p.id left join lateral (select body,photo,created_at from public.stage7_messages m where (m.sender=auth.uid() and m.recipient=p.id) or (m.recipient=auth.uid() and m.sender=p.id) order by created_at desc,id desc limit 1) l on true where public.stage7_allowed(p.id) and coalesce(s.archived,false)=archived_only limit 200) q $$;
create function public.stage7_thread(target uuid, before_at timestamptz default null) returns jsonb language plpgsql stable security definer set search_path='' as $$ begin
if not public.stage7_allowed(target) then raise exception 'Conversation unavailable'; end if;
return jsonb_build_object('name',(select display_name from public.profiles where id=target),'premium',public.stage6_premium(),'typing',coalesce((select typing_until>now() from public.stage7_state where owner=target and stage7_state.peer=auth.uid()),false),'online',coalesce((select seen_at>now()-interval '45 seconds' from public.stage7_state where owner=target and stage7_state.peer=auth.uid()),false),'messages',(select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at,q.id),'[]'::jsonb) from (select id,sender,body,photo,created_at,case when sender=auth.uid() and public.stage6_premium() then read_at else null end read_at from public.stage7_messages m where ((sender=auth.uid() and recipient=target) or (sender=target and recipient=auth.uid())) and (before_at is null or created_at<before_at) order by created_at desc,id desc limit 50) q)); end $$;
create function public.stage7_touch(target uuid, op text) returns void language plpgsql security definer set search_path='' as $$ begin
if not public.stage7_allowed(target) then raise exception 'Conversation unavailable'; end if;
insert into public.stage7_state(owner,peer) values(auth.uid(),target) on conflict do nothing;
if op='read' then update public.stage7_messages set read_at=now() where sender=target and recipient=auth.uid() and read_at is null; if found then perform public.stage7_signal(auth.uid(),target); end if;
elsif op='typing' then update public.stage7_state set typing_until=now()+interval '5 seconds',seen_at=now() where owner=auth.uid() and peer=target;
elsif op='online' then update public.stage7_state set seen_at=now() where owner=auth.uid() and peer=target;
elsif op in ('archive','unarchive','mute','unmute') then update public.stage7_state set archived=case when op='archive' then true when op='unarchive' then false else archived end,muted=case when op='mute' then true when op='unmute' then false else muted end where owner=auth.uid() and peer=target;
else raise exception 'Invalid action'; end if; end $$;
create function public.stage7_report(message uuid, reason text) returns void language plpgsql security definer set search_path='' as $$ begin
if not public.stage4_adult() or char_length(trim(coalesce(reason,''))) not between 3 and 500 then raise exception 'Invalid report'; end if;
insert into public.stage7_reports(reporter,message_id,evidence,reason) select auth.uid(),id,body,trim(reason) from public.stage7_messages where id=message and recipient=auth.uid(); if not found then raise exception 'Message unavailable'; end if; end $$;
create function public.stage7_admin() returns jsonb language plpgsql stable security definer set search_path='' as $$ begin if not public.stage4_adult() or not exists(select 1 from public.admins where user_id=auth.uid()) then raise exception 'Not permitted'; end if; return jsonb_build_object('messages',(select count(*) from public.stage7_messages),'reports',(select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) from (select * from public.stage7_reports order by created_at desc limit 100) q)); end $$;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('chat-photos','chat-photos',false,5242880,array['image/jpeg','image/png','image/webp']);
create function public.stage7_photo(path text) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.stage7_messages m where m.photo=path and ((m.sender=auth.uid() and public.stage7_allowed(m.recipient)) or (m.recipient=auth.uid() and public.stage7_allowed(m.sender)))) $$;
create function public.stage7_upload(path text) returns boolean language plpgsql stable security definer set search_path='' as $$ begin return split_part(path,'/',1)=auth.uid()::text and public.stage6_premium() and public.stage7_allowed(split_part(path,'/',2)::uuid); exception when invalid_text_representation then return false; end $$;
create policy stage7_photo_read on storage.objects for select to authenticated using(bucket_id='chat-photos' and public.stage7_photo(name));
create policy stage7_photo_upload on storage.objects for insert to authenticated with check(bucket_id='chat-photos' and public.stage7_upload(name));
revoke all on function public.stage7_signal(uuid,uuid) from public,anon,authenticated;
revoke all on function public.stage7_allowed(uuid),public.stage7_send(uuid,text,text),public.stage7_inbox(boolean),public.stage7_thread(uuid,timestamptz),public.stage7_touch(uuid,text),public.stage7_report(uuid,text),public.stage7_admin(),public.stage7_photo(text),public.stage7_upload(text) from public,anon;
grant execute on function public.stage7_allowed(uuid),public.stage7_send(uuid,text,text),public.stage7_inbox(boolean),public.stage7_thread(uuid,timestamptz),public.stage7_touch(uuid,text),public.stage7_report(uuid,text),public.stage7_admin(),public.stage7_photo(text),public.stage7_upload(text) to authenticated;
alter publication supabase_realtime add table public.stage7_events;
commit;
