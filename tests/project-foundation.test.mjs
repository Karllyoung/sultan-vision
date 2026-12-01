import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const read = (path) => readFile(new URL(`../${path}`, import.meta.url), 'utf8');

test('the existing prototype remains the Vite entry point', async () => {
  const html = await read('index.html');
  assert.match(html, /Sultan Vision/);
  assert.match(html, /id="graphics"/);
  assert.match(html, /id="rewards"/);
  assert.match(html, /function go\(id\)/);
});

test('initial schema covers required account data with row-level security', async () => {
  const sql = await read('supabase/migrations/20261201000000_initial_schema.sql');
  for (const table of ['profiles', 'user_settings', 'reward_ledger', 'reward_claims', 'memberships', 'notifications', 'saved_presets']) {
    assert.match(sql, new RegExp(`create table public\\.${table}\\b`));
    assert.match(sql, new RegExp(`alter table public\\.${table} enable row level security`));
  }
});

test('reward grants are idempotent and not directly writable by browser users', async () => {
  const sql = await read('supabase/migrations/20261201000000_initial_schema.sql');
  assert.match(sql, /reward_claims_one_welcome_per_user/);
  assert.match(sql, /reward_claims_one_daily_per_utc_date/);
  assert.match(sql, /function public\.claim_daily_reward\(\)/);
  assert.match(sql, /revoke insert, update, delete on public\.reward_claims, public\.reward_ledger from anon, authenticated/);
});
