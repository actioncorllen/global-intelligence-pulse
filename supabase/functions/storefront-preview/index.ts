// storefront-preview — founder-only draft-preview endpoint (PREPARED, NOT DEPLOYED: a new live endpoint is a
// production deployment and is held for explicit founder approval per the standing "no production deployment before
// approval / use staging" rule).
//
// Returns the live render contract (JSON — not HTML, so the Supabase functions-domain text/plain rewrite, P8, does
// not apply) composed by the SQL function fn_storefront_preview_contract (mig_586). Security is enforced in SQL
// (fn_is_founder + owner isolation) against the CALLER's JWT; this function uses the anon key + the caller's
// Authorization header and NEVER the service-role key, so a non-founder caller receives forbidden_founder_only.
// Read-only. Nothing is published.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const CORS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  const auth = req.headers.get('Authorization') || '';
  if (!auth) return json({ status: 'unauthorized', error: 'Authorization header required (founder session).' }, 401);

  let pageId: string | null = null;
  try {
    if (req.method === 'POST') { const b = await req.json().catch(() => ({})); pageId = b?.page_id ?? null; }
    if (!pageId) pageId = new URL(req.url).searchParams.get('page_id');
  } catch (_) { /* ignore */ }
  if (!pageId) return json({ status: 'bad_request', error: 'page_id is required' }, 400);

  const supa = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_ANON_KEY')!,
    { global: { headers: { Authorization: auth } }, auth: { persistSession: false } },
  );
  const { data, error } = await supa.rpc('fn_storefront_preview_contract', { p_page_id: pageId });
  if (error) return json({ status: 'error', error: error.message }, 400);
  return json(data, 200);
});
