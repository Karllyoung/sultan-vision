# Architecture and Stage 1 baseline

## Observed repository before Stage 1

The feature branch contained only a short `README.md` and a single 18.6 KB `index.html`. The HTML document owns the complete prototype: inline CSS, page markup, modal markup, and inline JavaScript. There was no package manifest, build tool, source tree, test suite, database migration, or backend integration. The UI itself labels the build a preview and says accounts are not connected to live services.

## Existing prototype runtime

- **Entry point:** root `index.html`, kept in place and used as Vite's HTML entry.
- **Styling:** inline CSS custom properties establish the dark background, blue/purple accents, cards, and responsive sidebar.
- **Navigation:** `go(id)` switches the `.page` sections; the `names` map supplies page headings.
- **Graphics Lab:** browser file input, canvas filters, local presets, and PNG download run entirely in the browser.
- **Rewards:** the displayed balance and daily claim are prototype behavior backed by `localStorage`, not an authoritative account ledger.
- **Other pages:** dashboard, performance information, membership comparison, language/settings controls, and help content are in the same document.

## Stage 1 foundation added

- Vite provides development, production build, and preview scripts while preserving the original HTML entry point.
- `src/lib/supabase.js` is an optional browser-client factory. It returns `null` until public project configuration is present; it does not change the existing prototype or log users in automatically.
- `supabase/migrations/20261201000000_initial_schema.sql` defines the first Auth-linked schema, row-level policies, a signup profile/settings provisioner, and a server-side daily reward claim function.
- Environment examples contain placeholders only. `.gitignore` excludes local environment files and build output.
- `npm test` checks that the original entry point and key schema/security boundaries remain present.

## Intended production request flow

Supabase Auth establishes a user session in the browser client. Database access is then constrained by PostgreSQL row-level security using `auth.uid()`. A signup database trigger creates the profile and settings and records the one-time welcome grant. The browser requests a daily reward through the `claim_daily_reward()` RPC; that transaction creates a unique claim record and corresponding points-ledger entry. The client can read its own rewards and notifications but cannot directly mint points or change subscription status. Privileged subscription updates and administrative adjustments belong in trusted server-side integrations, never in browser code.

The schema is a foundation, not a deployed backend: a project must apply the migration, configure Supabase Auth providers and redirect URLs, and supply local public project settings before any live account flow is possible.
