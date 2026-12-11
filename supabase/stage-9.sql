begin;
create table public.stage9_plans(id text primary key, label text not null, months integer not null check(months in (1,3,12)), cents integer not null check(cents between 100 and 1000000), active boolean not null default true);
insert into public.stage9_plans values ('monthly','Monthly',1,999,true),('quarterly','Quarterly',3,2499,true),('annual','Annual',12,7999,true);
create table public.stage9_coupons(code text primary key, percent integer not null check(percent between 1 and 90), active boolean not null default true);
create table public.stage9_orders(id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users on delete cascade, plan_id text not null references public.stage9_plans, months integer not null, cents integer not null, method text not null check(method in ('stripe','manual')), status text not null default 'pending' check(status in ('pending','paid','rejected')), reference text, provider_id text unique, created_at timestamptz not null default now(), paid_at timestamptz);
alter table public.stage9_plans enable row level security;
alter table public.stage9_coupons enable row level security;
alter table public.stage9_orders enable row level security;
revoke all on public.stage9_plans,public.stage9_coupons,public.stage9_orders from anon,authenticated;
create function public.stage9_plans_list() returns setof public.stage9_plans language sql stable security definer set search_path='' as $$ select * from public.stage9_plans where active order by months $$;
create function public.stage9_order(p text, method_name text, coupon text, ref text) returns public.stage9_orders language plpgsql security definer set search_path='' as $$
declare planrow public.stage9_plans; discount integer:=0; result public.stage9_orders;
begin
if not coalesce(public.stage4_adult(),false) then raise exception 'Eligible member required'; end if;
select * into strict planrow from public.stage9_plans where id=p and active;
if nullif(trim(coupon),'') is not null then select percent into strict discount from public.stage9_coupons where code=upper(trim(coupon)) and active; end if;
if method_name='manual' and length(trim(coalesce(ref,''))) not between 3 and 200 then raise exception 'Payment reference required'; end if;
insert into public.stage9_orders(user_id,plan_id,months,cents,method,reference) values(auth.uid(),p,planrow.months,greatest(100,planrow.cents*(100-discount)/100),method_name,left(ref,200)) returning * into result; return result;
end $$;
create function public.stage9_settle(order_id uuid, provider text, amount integer) returns void language plpgsql security definer set search_path='' as $$
declare o public.stage9_orders; begin
select * into strict o from public.stage9_orders where id=order_id for update;
if o.method='manual' then perform public.stage8_require(array['super']); elsif auth.role() is distinct from 'service_role' then raise exception 'Access denied'; end if;
if o.cents is distinct from amount or provider is null then raise exception 'Payment mismatch'; end if;
if o.status='paid' then if o.provider_id is distinct from provider then raise exception 'Payment mismatch'; end if; return; end if;
if o.status<>'pending' then raise exception 'Order not pending'; end if;
update public.stage9_orders set status='paid',provider_id=provider,paid_at=now() where id=o.id;
insert into public.memberships(user_id,plan,expires_at) values(o.user_id,'premium',now()+make_interval(months=>o.months)) on conflict(user_id) do update set plan='premium',expires_at=case when public.memberships.plan='premium' and public.memberships.expires_at is null then null else greatest(now(),coalesce(public.memberships.expires_at,now()))+make_interval(months=>o.months) end;
insert into public.stage8_audit(actor,action,target) values(auth.uid(),'payment:paid',o.id::text);
end $$;
create function public.stage9_history() returns setof public.stage9_orders language sql stable security definer set search_path='' as $$ select * from public.stage9_orders where user_id=auth.uid() order by created_at desc limit 100 $$;
create function public.stage9_admin(page_no integer default 1) returns jsonb language plpgsql stable security definer set search_path='' as $$ begin perform public.stage8_require(array['super']); return jsonb_build_object('plans',(select jsonb_agg(to_jsonb(p) order by months) from public.stage9_plans p),'coupons',(select coalesce(jsonb_agg(to_jsonb(c)),'[]') from public.stage9_coupons c),'orders',(select coalesce(jsonb_agg(to_jsonb(o) order by created_at desc),'[]') from (select * from public.stage9_orders order by created_at desc limit 20 offset (greatest(1,least(page_no,100000))-1)*20) o),'total',(select count(*) from public.stage9_orders),'revenue',(select coalesce(sum(cents),0) from public.stage9_orders where status='paid')); end $$;
create function public.stage9_manage(op text, payload jsonb) returns void language plpgsql security definer set search_path='' as $$ begin perform public.stage8_require(array['super']);
if op='plan' then update public.stage9_plans set cents=(payload->>'cents')::integer,active=(payload->>'active')::boolean where id=payload->>'id';
elsif op='coupon' then insert into public.stage9_coupons values(upper(trim(payload->>'code')),(payload->>'percent')::integer,(payload->>'active')::boolean) on conflict(code) do update set percent=excluded.percent,active=excluded.active;
elsif op='reject' then update public.stage9_orders set status='rejected' where id=(payload->>'id')::uuid and method='manual' and status='pending';
else raise exception 'Unknown operation'; end if;
insert into public.stage8_audit(actor,action,target) values(auth.uid(),'billing:'||op,coalesce(payload->>'id',payload->>'code')); end $$;
revoke all on function public.stage9_plans_list(),public.stage9_order(text,text,text,text),public.stage9_settle(uuid,text,integer),public.stage9_history(),public.stage9_admin(integer),public.stage9_manage(text,jsonb) from public,anon,authenticated;
grant execute on function public.stage9_plans_list() to anon,authenticated;
grant execute on function public.stage9_order(text,text,text,text),public.stage9_settle(uuid,text,integer),public.stage9_history(),public.stage9_admin(integer),public.stage9_manage(text,jsonb) to authenticated;
grant execute on function public.stage9_settle(uuid,text,integer) to service_role;
commit;
