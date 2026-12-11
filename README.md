# Catch Your Life — Stage 2
Upgrade an existing Stage 1 deployment by replacing the repository source with this project's contents. Keep existing Vercel environment variables and Supabase project. No SQL migration is needed; supabase/stage-1.sql is retained for fresh installations only. Do not rerun it on the existing database.

Node 20+: npm install, npm run dev, npm run build. Deploy to the existing Vercel project. Keep existing Supabase confirmation template and Site URL settings. For a fresh install only, see README-stage-1.md.

Stage 2 adds responsive landing page, original local SVG artwork and favicon, navigation, discovery preview, about, membership, safety, FAQs and refreshed authentication styling. No fake members or testimonials, no payments, no public profile access. Existing auth actions, database schema, member and admin access checks are unchanged.

After deployment test desktop/mobile navigation, registration, email confirmation, login/logout, dashboard and admin authorization. Build and browser testing are required before release. Not production-ready: implement verified age assurance, moderation, reporting, blocking, account deletion, legal policies and jurisdiction-specific compliance before public launch.
