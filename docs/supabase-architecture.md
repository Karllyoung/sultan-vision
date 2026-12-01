# Supabase architecture

## Authentication boundary

Use Supabase Auth for identity and session lifecycle. The frontend receives only the project URL and public anon/publishable key (`VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`). `src/lib/supabase.js` creates a browser client when both are configured and otherwise returns `null`; the legacy demo remains usable without them. Enable and configure email/password and any selected OAuth providers, email confirmation policy, site URL, and allowed redirect URLs in the Supabase dashboard. Do not treat user-editable Auth metadata as authorization data.

On `auth.users` insertion, the migration's `handle_new_auth_user()` trigger creates `profiles` and `user_settings`, then grants the configured initial 500-point welcome bonus in `reward_claims` and `reward_ledger` within the signup transaction. If the provisioner fails, signup fails rather than creating a partially provisioned account. Review this operational tradeoff when deploying customized signup hooks.

## Data model

- `profiles`: application-facing display name and avatar, keyed to `auth.users`.
- `user_settings`: per-user language, appearance, and notification preferences.
- `reward_claims`: idempotency records for one welcome claim and one daily claim per UTC date.
- `reward_ledger`: append-only points deltas; the balance is computed by summing entries, not stored as a client-editable profile field.
- `memberships`: subscription/provider status and billing period history. Only trusted service integrations should write provider state.
- `notifications`: user-scoped messages and read timestamps.
- `saved_presets`: user-owned named JSON settings for the Graphics Lab.

All user-owned records use the Auth user UUID. Row-level security is enabled throughout. User-facing policies permit reading only owned rows, editing only safe profile/preferences/preset fields, and marking owned notifications read. Reward records are read-only to authenticated clients; claim insertion is performed by a database function. Membership changes and notification creation are server-side responsibilities.

## Reward claim contract

`claim_daily_reward()` takes no user id or point amount from the caller. It derives identity from `auth.uid()`, uses the UTC date, and inserts a unique daily claim plus its 50-point ledger entry atomically. Repeated or concurrent calls for the same UTC day return `claimed: false` and do not mint additional points. The welcome reward is inserted by the signup trigger and protected by a unique per-user claim index. Product/legal review should confirm reward values, eligibility, and timezone policy before launch.

## Applying the initial migration

From a configured Supabase project, use the Supabase CLI's linked migration workflow (after reviewing the migration and confirming the target project):

```sh
supabase login
supabase link --project-ref YOUR_PROJECT_REF
supabase db push
```

For local development, start a local Supabase stack and apply migrations with the CLI. Keep actual local values in ignored `.env.local`; `.env.test.example` is placeholder-only. Never put a service-role key in a `VITE_*` variable, source file, or client bundle. The migration is not automatically applied by Vite.

## Not included in Stage 1

No sign-in UI is wired, no live Supabase project is configured, and no provider billing/webhook, email delivery, admin console, abuse controls, or production reward policy is implemented. A future stage should add auth UX and session-aware UI, test the policies/functions against a disposable Supabase instance, and integrate subscriptions only through signature-verified trusted server webhooks.
