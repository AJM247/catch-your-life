-- Run on a new dedicated Supabase project.
begin;
create table public.profiles (id uuid primary key references auth.users(id) on delete cascade, display_name text not null check(char_length(display_name) between 1 and 80), birth_date date not null, bio text not null default '', discoverable boolean not null default false, created_at timestamptz not null default now());
create table public.admins (user_id uuid primary key references auth.users(id) on delete cascade);
create table public.memberships (user_id uuid primary key references auth.users(id) on delete cascade, plan text not null default 'free' check(plan in ('free','premium')), expires_at timestamptz);
create table public.blocks (blocker uuid references auth.users(id) on delete cascade, blocked uuid references auth.users(id) on delete cascade, primary key(blocker,blocked), check(blocker<>blocked));
create table public.reports (id bigint generated always as identity primary key, reporter uuid references auth.users(id) on delete set null, reported uuid references auth.users(id) on delete set null, reason text not null check(char_length(reason) between 1 and 2000), created_at timestamptz default now());
create table public.likes (sender uuid references auth.users(id) on delete cascade, recipient uuid references auth.users(id) on delete cascade, primary key(sender,recipient), check(sender<>recipient));
create table public.messages (id bigint generated always as identity primary key, sender uuid references auth.users(id) on delete cascade, recipient uuid references auth.users(id) on delete cascade, body text not null check(char_length(body) between 1 and 4000), created_at timestamptz default now(), check(sender<>recipient));
alter table public.profiles enable row level security;
alter table public.admins enable row level security;
alter table public.memberships enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;
alter table public.likes enable row level security;
alter table public.messages enable row level security;
create policy profile_read on public.profiles for select to authenticated using(id=auth.uid());
create policy admin_read on public.admins for select to authenticated using(user_id=auth.uid());
create policy membership_read on public.memberships for select to authenticated using(user_id=auth.uid());
-- Other tables deliberately deny client access until feature-specific policies are implemented.
create function public.initialize_member() returns trigger language plpgsql security definer set search_path='' as $$
declare dob date; n text;
begin
 dob := (new.raw_user_meta_data->>'birth_date')::date;
 n := trim(new.raw_user_meta_data->>'display_name');
 if dob is null or dob > (current_date - interval '18 years')::date or n is null or char_length(n) not between 1 and 80 then raise exception 'Invalid adult registration'; end if;
 insert into public.profiles(id,display_name,birth_date) values(new.id,n,dob);
 insert into public.memberships(user_id) values(new.id);
 return new;
end; $$;
create trigger initialize_member after insert on auth.users for each row execute function public.initialize_member();
commit;
