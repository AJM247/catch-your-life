begin;
-- Apply after Stage 3.2. Do not rerun older migrations.
alter table public.profiles add column if not exists height_cm integer check(height_cm between 100 and 250), add column if not exists body_type text, add column if not exists education text, add column if not exists profession text, add column if not exists lifestyle text, add column if not exists interests text;
create or replace function public.stage4_adult() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.profiles where id=auth.uid() and birth_date between (current_date-interval '120 years')::date and (current_date-interval '18 years')::date and consent_at is not null and gender is not null and goal is not null) $$;
revoke all on function public.stage4_adult() from public,anon;
grant execute on function public.stage4_adult() to authenticated;
create or replace function public.stage4_save(b text,h integer,bt text,e text,p text,l text,i text,v boolean) returns void language plpgsql security definer set search_path='' as $$ begin
if not public.stage4_adult() or length(coalesce(b,''))>2000 or length(coalesce(bt,''))>100 or length(coalesce(e,''))>150 or length(coalesce(p,''))>150 or length(coalesce(l,''))>300 or length(coalesce(i,''))>500 then raise exception 'Invalid profile'; end if;
update public.profiles set bio=coalesce(b,''),height_cm=h,body_type=bt,education=e,profession=p,lifestyle=l,interests=i,discoverable=coalesce(v,false) where id=auth.uid(); end $$;
revoke all on function public.stage4_save(text,integer,text,text,text,text,text,boolean) from public,anon;
grant execute on function public.stage4_save(text,integer,text,text,text,text,text,boolean) to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('member-photos','member-photos',false,5242880,array['image/jpeg','image/png','image/webp']) on conflict(id) do update set public=false,file_size_limit=5242880,allowed_mime_types=excluded.allowed_mime_types;
create table if not exists public.member_photos(user_id uuid not null references auth.users(id) on delete cascade, slot integer not null check(slot between 1 and 6), path text not null unique, status text not null default 'pending' check(status in ('pending','approved','rejected')), created_at timestamptz not null default now(), primary key(user_id,slot), check(path= user_id::text || '/' || slot::text));
alter table public.member_photos enable row level security;
revoke all on public.member_photos from anon,authenticated;
grant select,delete on public.member_photos to authenticated;
grant insert(user_id,slot,path) on public.member_photos to authenticated;
grant update(status) on public.member_photos to authenticated;
create policy stage4_photo_read on public.member_photos for select to authenticated using(public.stage4_adult() and (user_id=auth.uid() or exists(select 1 from public.admins where user_id=auth.uid())));
create policy stage4_photo_insert on public.member_photos for insert to authenticated with check(public.stage4_adult() and user_id=auth.uid() and status='pending');
create policy stage4_photo_delete on public.member_photos for delete to authenticated using(user_id=auth.uid());
create policy stage4_photo_moderate on public.member_photos for update to authenticated using(public.stage4_adult() and exists(select 1 from public.admins where user_id=auth.uid())) with check(public.stage4_adult() and exists(select 1 from public.admins where user_id=auth.uid()));
create policy stage4_storage_read on storage.objects for select to authenticated using(bucket_id='member-photos' and public.stage4_adult() and ((storage.foldername(name))[1]=auth.uid()::text or exists(select 1 from public.admins where user_id=auth.uid())));
create policy stage4_storage_insert on storage.objects for insert to authenticated with check(bucket_id='member-photos' and public.stage4_adult() and exists(select 1 from public.member_photos p where p.user_id=auth.uid() and p.path=storage.objects.name and p.status='pending'));
create policy stage4_storage_delete on storage.objects for delete to authenticated using(bucket_id='member-photos' and (storage.foldername(name))[1]=auth.uid()::text);
commit;
