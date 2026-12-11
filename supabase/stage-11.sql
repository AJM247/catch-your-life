begin;
create table public.stage11_categories(slug text primary key check(slug ~ '^[a-z0-9-]{1,80}$'),name text not null check(length(name) between 1 and 100));
create table public.stage11_content(id uuid primary key default gen_random_uuid(),kind text not null check(kind in ('post','page')),slug text not null check(slug ~ '^[a-z0-9-]{1,100}$'),title text not null check(length(title) between 1 and 200),body text not null check(length(body)<=100000),category text references public.stage11_categories(slug) on delete set null,tags text not null default '',image text not null default '',alt text not null default '',seo_title text not null default '',description text not null default '',author text not null default 'Catch Your Life',status text not null default 'draft' check(status in ('draft','published')),publish_at timestamptz not null default now(),updated_at timestamptz not null default now(),unique(kind,slug));
create table public.stage11_settings(id int primary key check(id=1),seo_title text not null default 'Catch Your Life',description text not null default 'Dating with intention',analytics text not null default '',google_verify text not null default '',bing_verify text not null default '');
insert into public.stage11_settings(id) values(1);
create table public.stage11_redirects(source text primary key check(source ~ '^/go/[a-z0-9-]+$'),destination text not null check(destination ~ '^/(blog|pages)/[a-z0-9-]+$'));
create table public.stage11_media(path text primary key,created_at timestamptz default now());
create function public.stage11_admin() returns boolean language sql stable security definer set search_path='' as $$ select coalesce(public.stage8_role()='super',false) and public.stage8_active(auth.uid()) $$;
revoke all on function public.stage11_admin() from public; grant execute on function public.stage11_admin() to anon,authenticated;
alter table public.stage11_content enable row level security;
alter table public.stage11_categories enable row level security;
alter table public.stage11_settings enable row level security;
alter table public.stage11_redirects enable row level security;
alter table public.stage11_media enable row level security;
create policy cms_public on public.stage11_content for select using(status='published' and publish_at<=now());
create policy cms_admin on public.stage11_content for all to authenticated using(public.stage11_admin()) with check(public.stage11_admin());
create policy cats_public on public.stage11_categories for select using(true);
create policy cats_admin on public.stage11_categories for all to authenticated using(public.stage11_admin()) with check(public.stage11_admin());
create policy settings_public on public.stage11_settings for select using(true);
create policy settings_admin on public.stage11_settings for update to authenticated using(public.stage11_admin()) with check(public.stage11_admin());
create policy redirects_public on public.stage11_redirects for select using(true);
create policy redirects_admin on public.stage11_redirects for all to authenticated using(public.stage11_admin()) with check(public.stage11_admin());
create policy media_admin on public.stage11_media for all to authenticated using(public.stage11_admin()) with check(public.stage11_admin());
grant select on public.stage11_content,public.stage11_categories,public.stage11_settings,public.stage11_redirects to anon,authenticated;
grant insert,update,delete on public.stage11_content,public.stage11_categories,public.stage11_redirects,public.stage11_media to authenticated;
grant select on public.stage11_media to authenticated; grant update on public.stage11_settings to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('cms-media','cms-media',true,5242880,array['image/jpeg','image/png','image/webp']);
create policy cms_upload on storage.objects for insert to authenticated with check(bucket_id='cms-media' and public.stage11_admin());
create policy cms_read on storage.objects for select to authenticated using(bucket_id='cms-media' and public.stage11_admin());
create function public.stage11_audit() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.stage8_audit(actor,action,target) values(auth.uid(),'cms:'||TG_TABLE_NAME||':'||TG_OP,coalesce(to_jsonb(new),to_jsonb(old))->>'slug'); return null; end $$;
revoke all on function public.stage11_audit() from public,anon,authenticated;
create trigger cms_audit after insert or update or delete on public.stage11_content for each row execute function public.stage11_audit();
insert into public.stage11_categories values ('dating-advice','Dating Advice'),('relationships','Relationships'),('safety','Online Dating Safety'),('marriage','Love & Marriage'),('communication','Communication Tips'),('stories','Success Stories'),('finding-your-partner','Finding Your Partner'),('news','Platform News');
insert into public.stage11_content(kind,slug,title,body,category,description,status) values
('post','dating-with-intention','Dating with intention','<p>Start by identifying what a serious relationship means to you. Consider values, lifestyle and the kind of future you hope to build.</p><h2>Be clear without rushing</h2><p>Share your intentions early, ask open questions and give trust time to develop. A compatible partner respects your pace.</p><p>Reflect after each conversation on whether you felt heard and respected.</p>','dating-advice','Practical ways to approach serious dating with clarity.','published'),
('post','better-conversations','Building better conversations','<p>Good conversations involve curiosity and listening. Ask about everyday experiences rather than treating a date like an interview.</p><h2>Listen actively</h2><p>Give your partner time to answer. Reflect what you heard and ask whether you understood correctly. Share your own perspective without pressure.</p>','communication','Build connection through thoughtful communication.','published'),
('post','safer-first-dates','Planning a safer first date','<p>Meet in a public place, arrange your own transportation and tell a trusted person your plans. Keep personal financial details private.</p><h2>Recognize warning signs</h2><p>Requests for money, pressure to move off-platform or demands for intimate images deserve caution. Block and report suspicious accounts. Leave whenever you feel uncomfortable.</p>','safety','Practical safety steps for meeting someone new.','published'),
('post','healthy-boundaries','Healthy boundaries in relationships','<p>Boundaries describe what you are comfortable with and how you will respond when that changes. They are not rules for controlling another person.</p><h2>Communicate respectfully</h2><p>State your needs clearly, respect a no and revisit agreements as your relationship grows. Consent must be freely given and can be withdrawn.</p>','relationships','Understand and communicate healthy relationship boundaries.','published'),
('post','authentic-profile','Create an authentic dating profile','<p>Choose recent photos and describe interests that genuinely matter to you. Explain what kind of relationship you seek without revealing sensitive personal details.</p><h2>Make it specific</h2><p>Instead of listing generic hobbies, mention a favorite activity or a weekend routine. Invite a conversation with a simple question. Update your profile as your interests change.</p>','finding-your-partner','Write a dating profile that reflects your real interests.','published');
insert into public.stage11_content(kind,slug,title,body,status) values ('page','faq','Frequently asked questions','<h2>Who can join?</h2><p>Adults aged 18 and older seeking meaningful connections.</p><h2>How do I report a concern?</h2><p>Use the report or block controls on a member profile or conversation.</p>','published'),('page','contact','Contact us','<p>Support contact details will be added before launch. Use the in-platform reporting tools for member safety concerns.</p>','draft'),('page','cookie-policy','Cookie policy draft','<p>Review authentication cookies and optional analytics before publishing a final cookie notice.</p>','draft');
commit;
