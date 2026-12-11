# Catch Your Life - Stage 1
Starter only; not production-ready. Requires Node 20+ and a new Supabase project.
1. Run supabase/stage-1.sql once in the new project's SQL editor.
2. Copy .env.example to .env.local and fill in project URL and public anon key (never service role).
3. Run npm install, then npm run dev. Open http://localhost:3000.
4. In Supabase Auth URL configuration set Site URL to your local or deployed origin. Enable email confirmation. In the Confirm signup email template use {{ .SiteURL }}/auth/confirm?token_hash={{ .TokenHash }} as the confirmation link.
5. Register and confirm an adult test account. To grant admin access, run in SQL editor: insert into public.admins(user_id) select id from auth.users where email = 'YOUR_CONFIRMED_EMAIL'; Replace the placeholder. Visit /admin.
6. Push to a private GitHub repository, import in Vercel, configure the two public environment variables, deploy, and update Supabase Site URL to your deployed HTTPS origin.
7. Test registration, underage rejection, confirmation, login/logout, non-admin denial, admin access and RLS isolation using two test accounts.

Stage 1 has a landing page, email authentication, private profile and membership records, admin gate and locked schema placeholders for likes, blocks, reports and messages. No payments, public profiles, matching, chat, photo uploads or moderation UI yet. Age is self-declared, not verified. Before public launch implement privacy policy, terms, account deletion, moderation, abuse controls, rate limiting, age assurance and jurisdiction-specific compliance. Configure production SMTP. Dependencies and deployment have not been tested in this environment. Do not run the migration against an existing unrelated project.
