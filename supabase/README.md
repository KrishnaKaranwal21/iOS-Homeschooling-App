# Supabase (backend)

Database setup for Learnook, kept in the repo so dev and production get exactly the same thing.

- `migrations/20261219000001_profiles_and_social.sql`: profiles, blocks and reports, connections, gatherings
  (events, bookings, questions) and chats, each with Row Level Security.
- `migrations/20261219000002_cloud_backup_and_account.sql`: the optional paid cloud backup of children's
  learning data (writes need an active subscription recorded on the server) and `delete_my_account()`.

Projects: `learnook-dev` (testing) and later `learnook-prod`, both in the Mumbai region, on the free plan.

Apply the files in order, either in the dashboard's SQL editor or with the Supabase CLI
(`npx supabase link --project-ref <ref>` then `npx supabase db push`).

The app only ever holds the project URL and the public anon key. The service-role key and the database password
never go into the repo or the app.

## Sample data (dev project only)

`seed/dev_seed.sql` fills the **dev** project with the app's sample parents, gatherings, bookings, questions and
past chats, and connects every real account to a few sample parents (with chats and one request to answer).
Real accounts already connected to each other get a past chat too. Run it in the SQL Editor after the migrations.
It is safe to run again. Never run it on production. Sample accounts use emails ending in `@sample.learnook.test`.
