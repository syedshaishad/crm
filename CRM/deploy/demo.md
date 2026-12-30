# Public demo server

A throwaway copy of the CRM that visitors can explore freely: one shared
demo login, short sessions, and an hourly wipe back to the seeded demo
dataset — so nothing a visitor does can break the demo for the next person.

## Safety model

- `DEMO_MODE=true` is the master switch (default off). The reset command
  refuses to run while it is off.
- `demo:reset` (hourly schedule) truncates every business table except
  `migrations`, `settings` and `users`, deletes all non-demo users, flushes
  sessions/tokens/cache, clears private uploads, then re-seeds via
  `DemoServerSeeder`. Licence files live outside the database and are
  never touched.
- `DemoGuard` middleware blocks the shared demo account from licence,
  updates, user management, API-token/webhook admin, backups, Trash purge
  and credential changes.
- Set `SESSION_LIFETIME=60` on the demo server so idle sessions end after
  an hour even between resets.

## Setup on a fresh server

1. Deploy the release package as usual (`deploy/build-package.php` output,
   installer wizard at `/install`), pointing the domain at `public/`.
2. Activate the demo domain’s licence (Settings → License) — the demo is a
   normal licensed install, just with demo data.
3. In `.env` set:

   ```
   DEMO_MODE=true
   SESSION_LIFETIME=60
   ```

4. Seed the first demo dataset:

   ```
   php artisan demo:reset
   ```

5. Make sure the scheduler runs every minute (cron `schedule:run`, or the
   built-in web heartbeat if the host has no cron — the hourly reset then
   fires on the first request after the hour).

## Sharing the demo

- Landing page: `https://your-demo-domain/demo` — shows the shared
  credentials and a one-click “Start the demo” button.
- Mobile app: same server URL, email `demo@demo.local`,
  password `Demo1234!` (both configurable via `DEMO_EMAIL` /
  `DEMO_PASSWORD`).

Notes & limits: all visitors share the one demo account within the hour,
so they can see each other’s changes until the reset. That is intentional
for a lightweight public demo; per-visitor isolated accounts would need a
separate account pool and is out of scope here.
