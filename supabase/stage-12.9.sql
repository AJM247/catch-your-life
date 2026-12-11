begin;
create table public.stage129_demo(id integer primary key, name text not null, gender text not null check(gender in ('female','male')), age integer not null check(age between 21 and 45), city text not null, bio text not null, style text not null, enabled boolean not null default true);
create table public.stage129_settings(id integer primary key check(id=1), enabled boolean not null default true, replies boolean not null default true, welcome text not null default 'Welcome to the fictional demo lounge. No real person is represented here.', reply text not null default 'This is a scripted demo reply. What qualities matter to you in a relationship?');
insert into public.stage129_settings(id) values(1);
insert into public.stage129_demo(id,name,gender,age,city,bio,style)
select i, (case when i<=50 then (array['Amelia','Sofia','Maya','Zara','Nora','Layla','Isabel','Hana','Aisha','Emma'])[(i-1)%10+1] else (array['Adam','Noah','Omar','Leo','Daniel','Samir','Ethan','Ali','Lucas','Ryan'])[(i-1)%10+1] end)||' '||(array['Reed','Vale','Lane','West','Stone'])[((i-1)%50)/10+1],case when i<=50 then 'female' else 'male' end,21+(i*7)%25,(array['London','Toronto','Dubai','Sydney','Istanbul','Berlin','Lisbon','Singapore','Cape Town','Kuala Lumpur'])[(i*3)%10+1], 'Fictional adult who enjoys '||(array['reading','cooking','hiking','music','art','travel','gardening','photography','fitness','films'])[(i-1)%10+1]||' and values honest communication.',case when i<=50 then case when i<=15 then 'Casual' when i<=25 then 'Romantic' when i<=35 then 'Glamorous' when i<=45 then 'Fashion' else 'Sporty' end else (array['Casual','Professional','Romantic','Fashion','Sporty'])[(i-1)%5+1] end from generate_series(1,100) i;
alter table public.stage129_demo enable row level security;
alter table public.stage129_settings enable row level security;
revoke all on public.stage129_demo,public.stage129_settings from public,anon,authenticated;
create function public.stage129_read(admin_mode boolean default false) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
if admin_mode then perform public.stage8_require(array['super']); else if not public.stage4_adult() then raise exception 'Adult profile required'; end if; end if;
return jsonb_build_object('settings',(select to_jsonb(s) from public.stage129_settings s where id=1),'profiles',(select coalesce(jsonb_agg(to_jsonb(d) order by d.id),'[]'::jsonb) from public.stage129_demo d where admin_mode or (d.enabled and (select enabled from public.stage129_settings where id=1)))); end $$;
create function public.stage129_manage(op text, ids integer[], payload jsonb) returns void language plpgsql security definer set search_path='' as $$ begin
perform public.stage8_require(array['super']);
if op='settings' then update public.stage129_settings set enabled=coalesce((payload->>'enabled')::boolean,false),replies=coalesce((payload->>'replies')::boolean,false),welcome=left(coalesce(payload->>'welcome',''),500),reply=left(coalesce(payload->>'reply',''),500) where id=1;
elsif op in ('enable','disable') then update public.stage129_demo set enabled=(op='enable') where id=any(ids);
elsif op='delete' then delete from public.stage129_demo where id=any(ids);
else raise exception 'Invalid operation'; end if;
insert into public.stage8_audit(actor,action,target) values(auth.uid(),'demo:'||op,array_to_string(ids,',')); end $$;
revoke all on function public.stage129_read(boolean),public.stage129_manage(text,integer[],jsonb) from public,anon;
grant execute on function public.stage129_read(boolean),public.stage129_manage(text,integer[],jsonb) to authenticated;
commit;
