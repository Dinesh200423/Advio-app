# ADVIO backend (Supabase)

Postgres with row-level security does the real work: every rule about who sees and changes what
lives in the database, so the phone app, a future web app and any script all get the same answers.
Two small Edge Functions handle what needs the admin key or a payment provider.

```
migrations/
  20261223000000_reset_legacy.sql   removes the v1.0.3 single-studio schema (no data is kept)
  20261223000100_tables.sql         businesses, members, subscriptions, leads, customers, projects,
                                    tasks, activities, quotations, invoices, payments, expenses,
                                    notifications, audit_log, device_tokens, billing_events
  20261223000200_security.sql       roles, row-level security, team rules, column grants
  20261223000300_logic.sql          totals, numbering, payment rules, alerts, audit trail,
                                    create_business / invite_member / convert_lead
  20261223000400_jobs.sql           hourly due alerts, subscription expiry, billing events, realtime
  20261223000500_branding.sql       GSTIN / tax number, payment details, private logo storage
  20261223000600_gst.sql            state codes, place of supply, HSN/SAC and a tax rate per line
  20261223000700_catalog.sql        item catalogue (prices; managers and above only)
functions/
  invite-member/                    adds a person (role checked by the database) and emails them
  billing-webhook/                  applies signed subscription events from the payment provider
tests/                              92 tests: a real Postgres (PGlite) running the migrations
```

## How it fits together

| Concern | Where it is decided |
|---|---|
| One business per account, data never crosses businesses | `business_id` on every row + RLS + composite foreign keys |
| Owner / admin / manager / staff | `private.my_role()`, policies in `security.sql` |
| Staff only see their own leads, tasks, projects and those customers | `private.my_project_ids()`, `private.my_customer_ids()` |
| Staff see no money | quotations, invoices, payments, expenses: owner, admin, manager only |
| Team rules (no self-promotion, owner untouchable, admins manage managers and staff) | `guard_member_change` trigger, `invite_member()` |
| Trial and lock: read-only when expired, nothing deleted | `private.is_open()` in every write policy |
| Totals, tax, document numbers | triggers; the app cannot write those columns |
| Payments never exceed what is owed, only on issued invoices | `guard_payment` trigger (locks the invoice row) |
| Alerts (assigned, issued, paid, due, overdue, trial ending) | triggers + `private.sync_due_alerts()` hourly |
| Who changed what | `audit_log`, readable by owner and admin |
| Subscription changes | only `apply_billing_event()` (service role), idempotent per event id |

The app writes optimistically: a change shows at once, is saved, and is rolled back with a clear
message if the database refuses it. Live updates (Realtime, which also respects RLS) keep every
phone current, and the subscription row is watched so a payment unlocks the app immediately.

## Running the tests

No Docker needed. From `supabase/tests`:

```
npm install
npm test
```

This applies every migration to an in-process Postgres 17 (PGlite) with a small shim for
Supabase's `auth` schema and roles, then checks tenancy, every role, team rules, billing rules,
the lock, alerts, the audit trail and both Edge Functions (including a signed webhook end to end).

The Flutter side has its own tests (`flutter test`), including one that reads `security.sql` and
fails if the app ever sends a column the database does not grant.

## Setting up a project

Run every CLI command from the repo root. `supabase/config.toml` marks this folder as the project;
without it the CLI walks up to any other `supabase/` folder it finds (there is one in the home
folder) and would push that project's migrations instead. Adding
`--workdir C:/Users/Admin/Development/Freelancer-app` makes it explicit.

**Live project:** Advio-App (`xrfckzmzphmpadzcmzpt`) runs this schema since 23 Dec 2026.

1. **Link the CLI** to the project (once, from the repo root):
   ```
   npx supabase login
   npx supabase link --project-ref YOUR-PROJECT-REF
   ```
2. **Auth settings** (Dashboard > Authentication):
   - Sign-ups **on** (new businesses register themselves), email confirmations **on**.
   - URL configuration: add `advio://auth` to the redirect URLs. Email links then open the app.
3. **Scheduled jobs:** enable the `pg_cron` extension (Dashboard > Database > Extensions) before
   pushing, and the jobs schedule themselves. Without it, alerts still fire on events; only the
   time-based ones (due today, overdue, trial ending) wait for it.
4. **Apply the schema:**
   ```
   npx supabase db push
   ```
   If the project already ran the v1.0.3 migrations, mark those old versions as reverted first
   (`npx supabase migration list` shows them), then push:
   ```
   npx supabase migration repair --status reverted 20261124000000 20261124000100 20261124000200 20261124000300 20261124000400 20261124000500
   npx supabase db push
   ```
   The first new migration drops the old tables. **This deletes the old app's data.**
5. **Edge Functions:**
   ```
   npx supabase functions deploy invite-member
   npx supabase secrets set BILLING_WEBHOOK_SECRET=<a long random string>
   npx supabase functions deploy billing-webhook --no-verify-jwt
   ```
   Optional: `npx supabase secrets set INVITE_REDIRECT_URL=advio://auth`.
   The admin (service role) key is given to functions by Supabase. **Never put it in the app,
   in `env.json` or in git.**
6. **The app:** copy `env.example.json` to `env.json` (git-ignored), fill in the project URL and
   the anon / publishable key, then `flutter run --dart-define-from-file=env.json`.
   Without `env.json` the app runs on its own with the sample workspace only.

## Payments

The provider is not chosen yet. `billing-webhook` accepts one neutral event format, signed with
HMAC-SHA256 (`X-Advio-Signature: t=<unix seconds>,v1=<hex>` over `"<t>.<raw body>"`, five minute
window). When a provider is picked, add a small adapter that verifies the provider's own
signature and maps its events to:

`subscription.activated`, `subscription.renewed`, `payment.failed`, `subscription.cancelled`,
`subscription.expired`, `subscription.suspended`

Until then, a plan can be switched on by hand from the SQL editor:

```sql
select apply_billing_event('manual-2027-01-acme', 'subscription.activated',
  '<business id>', now() + interval '30 days', '{"provider": "manual"}');
```

## Adding people

Team > Add person in the app calls `invite-member`. The database checks the role rules, the
person gets an email, and their login is linked to the team the moment they confirm it.
Deactivating someone in the app cuts their access immediately.
