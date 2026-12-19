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

## Push notifications (one-time setup)

The app saves each phone's push token (`device_tokens`), and the database triggers in `…000011_push.sql` send
each new message, connection request or acceptance, booking, question and answer to the `push` Edge Function
(`functions/push/index.ts`), which sends it through Apple. Until the steps below are done, nothing is sent and
the app works as before.

1. **Apple Developer** (Certificates, Identifiers & Profiles):
   - Identifiers → the app's ID (`KK.Homeschool`) → turn on **Push Notifications**.
   - Keys → **+** → tick **Apple Push Notifications service (APNs)** → download the `.p8` file (only once!).
     Note the **Key ID** and your **Team ID** (top right of the page).
2. **Supabase → Edge Functions → Deploy a new function → Via editor**: name it `push`, paste
   `functions/push/index.ts`, deploy. In the function's settings turn **Verify JWT off** (the function checks its
   own secret instead).
3. **SQL Editor** — save the function's address and a new random secret in Vault:
   ```sql
   select vault.create_secret('https://<project ref>.supabase.co/functions/v1/push', 'push_function_url');
   select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'push_webhook_secret');
   select decrypted_secret from vault.decrypted_secrets where name = 'push_webhook_secret';
   ```
   Copy the secret the last line shows.
4. **Edge Functions → Secrets** — add:
   `PUSH_WEBHOOK_SECRET` (from step 3), `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_TOPIC` = `KK.Homeschool`, and
   `APNS_PRIVATE_KEY` = the whole text of the `.p8` file (including the BEGIN and END lines).

Never put the `.p8` key, the webhook secret or the service-role key in the app, the repo or a chat.
Debug builds (Xcode, simulator) use Apple's sandbox; TestFlight and App Store builds use production — the app
tells the server which one per token. To check delivery: Edge Functions → push → Logs.
