import { createClient } from '@supabase/supabase-js';

let client;

/**
 * Return the configured browser Supabase client, or null while the prototype is
 * running without backend credentials. Call this only from browser-side code.
 */
export function getSupabaseClient() {
  const { VITE_SUPABASE_URL: url, VITE_SUPABASE_ANON_KEY: anonKey } = import.meta.env;
  if (!url || !anonKey) return null;

  client ??= createClient(url, anonKey, {
    auth: {
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: true,
    },
  });
  return client;
}
