-- Apply after Stage 3. No account or table deletion.
begin;
create or replace function public.initialize_member() returns trigger
language plpgsql security definer set search_path='' as $$
declare dob date; n text; accepted timestamptz;
begin
 n := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'),''),nullif(trim(new.raw_user_meta_data->>'full_name'),''),'Member'),80);
 -- Dashboard-created and OAuth accounts without DOB remain incomplete/private.
 if new.raw_app_meta_data->>'provider' = 'email' and nullif(new.raw_user_meta_data->>'birth_date','') is not null then
   dob := (new.raw_user_meta_data->>'birth_date')::date;
   if dob > (current_date - interval '18 years')::date or dob < (current_date - interval '120 years')::date then
     raise exception 'Adult registration required';
   end if;
   if new.raw_user_meta_data->>'adult_confirmed' = 'true' and new.raw_user_meta_data->>'terms_accepted' = 'true' then accepted := now(); end if;
 end if;
 insert into public.profiles(id,display_name,birth_date,consent_at,discoverable) values(new.id,n,dob,accepted,false) on conflict(id) do nothing;
 insert into public.memberships(user_id) values(new.id) on conflict(user_id) do nothing;
 return new;
end; $$;
-- Repair missing profile/membership rows for existing auth accounts without inventing age or consent.
insert into public.profiles(id,display_name,discoverable)
select id,left(coalesce(nullif(trim(raw_user_meta_data->>'display_name'),''),'Member'),80),false from auth.users
on conflict(id) do nothing;
insert into public.memberships(user_id) select id from auth.users on conflict(user_id) do nothing;
commit;
