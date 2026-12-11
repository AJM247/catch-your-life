begin;
alter table public.profiles alter column birth_date drop not null;
alter table public.profiles add column if not exists gender text, add column if not exists partner text, add column if not exists country text, add column if not exists city text, add column if not exists goal text, add column if not exists age_min integer default 18, add column if not exists age_max integer default 99, add column if not exists consent_at timestamptz;
create or replace function public.initialize_member() returns trigger language plpgsql security definer set search_path='' as $$
declare dob date; n text;
begin
 n := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'),''),nullif(trim(new.raw_user_meta_data->>'full_name'),''),'Member'),80);
 if new.raw_app_meta_data->>'provider' = 'email' then
 dob := (new.raw_user_meta_data->>'birth_date')::date;
 if dob is null or dob > (current_date - interval '18 years')::date then raise exception 'Adult registration required'; end if;
 end if;
 insert into public.profiles(id,display_name,birth_date) values(new.id,n,dob);
 insert into public.memberships(user_id) values(new.id);
 return new;
end; $$;
create or replace function public.save_member_details(n text,dob date,g text,p text,c text,ct text,gl text,amin integer,amax integer,visible boolean,consent boolean) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or consent is distinct from true or dob is null or dob > (current_date - interval '18 years')::date or dob < (current_date - interval '120 years')::date or char_length(trim(n)) not between 1 and 80 or g not in ('woman','man','nonbinary','other') or p not in ('woman','man','everyone') or gl not in ('long-term','marriage') or char_length(trim(c)) not between 1 and 100 or char_length(trim(ct)) not between 1 and 100 or amin not between 18 and 99 or amax not between amin and 99 then raise exception 'Invalid profile details'; end if;
 update public.profiles set display_name=trim(n),birth_date=dob,gender=g,partner=p,country=trim(c),city=trim(ct),goal=gl,age_min=amin,age_max=amax,discoverable=coalesce(visible,false),consent_at=coalesce(consent_at,now()) where id=auth.uid();
end; $$;
revoke all on function public.save_member_details(text,date,text,text,text,text,text,integer,integer,boolean,boolean) from public,anon;
grant execute on function public.save_member_details(text,date,text,text,text,text,text,integer,integer,boolean,boolean) to authenticated;
create or replace function public.delete_own_account() returns void language plpgsql security definer set search_path='' as $$ begin if auth.uid() is null then raise exception 'Authentication required'; end if; delete from auth.users where id=auth.uid(); end; $$;
revoke all on function public.delete_own_account() from public,anon;
grant execute on function public.delete_own_account() to authenticated;
commit;
