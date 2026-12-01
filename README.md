# Sultan Vision

Sultan Vision is a dark-luxury visual enhancement platform prototype. The existing browser experience includes a dashboard, local image adjustments and presets, a performance information page, rewards and membership previews, settings, and a help centre. Its current reward balance and account details are demo content; this foundation does not claim that authentication, payments, or reward claims are live.

## Run locally

Requires Node.js 20.19+.

```sh
npm install
cp .env.example .env.local
npm run dev
```

Open the local URL printed by Vite. The prototype works without Supabase credentials. To connect a development Supabase project later, set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in `.env.local`; only the public anon/publishable key belongs in browser configuration. Never use a service-role key in the browser or commit credentials.

```sh
npm test
npm run build
npm run preview
```

Vite serves the existing root `index.html` directly; it has not been replaced or moved. `npm test` runs the Node built-in test runner.

## Current architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the observed prototype structure, runtime behavior, and the production-boundary plan. See [docs/supabase-architecture.md](docs/supabase-architecture.md) for the proposed identity, data access, and authorization flows. The initial database migration is in `supabase/migrations/`.

## Production status

This stage adds build tooling and a database/auth foundation. The existing interface remains a client-only prototype unless a later stage explicitly connects it to Supabase. Subscription billing, image processing, device monitoring, and trusted reward administration require their own production services and are not implemented by this foundation.
