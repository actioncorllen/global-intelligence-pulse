// STRATELOQ — BE372. Bright Data market-intelligence edge adapter. PREPARED, NOT DEPLOYED.
//
// FAIL-CLOSED by construction: this adapter performs NO live Bright Data request unless ALL gates pass,
// and they cannot pass today — Bright Data readiness (live_calls_permitted) is false, no API credential is
// set, and no founder-authorised provider_call_budget exists. It is the server-side authentication + endpoint
// scaffold for when the founder authorises live acquisition. No scraping fallback; no raw payload is returned
// to the client; only a derived-aggregate hand-off to the ingest RPCs. Mirrors the aliexpress-ds fail-closed pattern.
//
// Verified contract (official docs, 2026-12-01):
//   SERP API / Direct:  POST https://api.brightdata.com/request   Authorization: Bearer <API_KEY>   body: { zone, url|query, ... }
//   Web Scraper API:    POST https://api.brightdata.com/datasets/v3/trigger?dataset_id=<id>  -> { snapshot_id }
//                       GET  https://api.brightdata.com/datasets/v3/progress/<snapshot_id>
//                       GET  https://api.brightdata.com/datasets/v3/snapshot/<snapshot_id>?format=json
//
// Gate chain (all required; fail-closed): readiness.live_calls_permitted -> API key secret present ->
//   approved provider_call_budget consumed atomically (fn_provider_budget_try_consume) -> allowed method only.
// Normalisation + persistence is delegated to the DB RPCs fn_brightdata_ecommerce_ingest / fn_brightdata_serp_density_signal,
// which are themselves fail-closed and stamp source=BRIGHTDATA_*; the adapter never writes evidence tables directly.

import { createClient } from "jsr:@supabase/supabase-js@2";

const GATEWAY = "https://api.brightdata.com";
const ALLOWED_METHODS = ["ecommerce.product", "serp.density"] as const; // read-only; no account/raw-export methods
type Method = (typeof ALLOWED_METHODS)[number];

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ ok: false, reason: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return json({ ok: false, reason: "server_misconfigured" }, 500);
  const db = createClient(url, serviceKey);

  let payload: Record<string, unknown>;
  try { payload = await req.json(); } catch { return json({ ok: false, reason: "bad_json" }, 400); }

  const method = String(payload.method ?? "") as Method;
  if (!ALLOWED_METHODS.includes(method)) return json({ ok: false, reason: "method_not_allowed", allowed: ALLOWED_METHODS }, 400);

  // GATE 1 — readiness (fail-closed). Today this returns live_calls_permitted=false and the adapter stops here.
  const { data: readiness } = await db.rpc("fn_brightdata_integration_readiness");
  const livePermitted = Boolean(readiness && (readiness as Record<string, unknown>).live_calls_permitted);
  if (!livePermitted) {
    return json({
      ok: false,
      reason: "brightdata_not_ready",
      readiness,
      note: "Fail-closed: live_calls_permitted=false. No live Bright Data request performed. Awaiting API credentials + founder-authorised acquisition budget + exact dataset_ids.",
    }, 200);
  }

  // GATE 2 — credential present (never a real value committed; supplied as a secret at live-enablement).
  const apiKey = Deno.env.get("PULSE_BRIGHTDATA_API_KEY");
  if (!apiKey) return json({ ok: false, reason: "no_credentials_fail_closed" }, 200);

  // GATE 3 — approved, atomic, market-scoped budget (metered fail-closed; approved N can never become N+1).
  const tenant = String(payload.tenant ?? "");
  const market = String(payload.market ?? "");
  const providerKey = method === "serp.density" ? "BRIGHTDATA_SERP" : "BRIGHTDATA_ECOMMERCE";
  const { data: budget } = await db.rpc("fn_provider_budget_try_consume", {
    p_provider: providerKey, p_user_id: tenant, p_market: market,
  });
  if (!budget || !(budget as Record<string, unknown>).allowed) {
    return json({ ok: false, reason: "budget_refused_fail_closed", budget }, 200);
  }

  // GATE 4 — perform the verified, read-only request, then hand the response to the fail-closed ingest RPC.
  // (Reached only post-enablement. Implemented minimally; exact dataset_id + request body finalised at enablement.)
  try {
    const authHeaders = { "authorization": `Bearer ${apiKey}`, "content-type": "application/json" };
    let providerResponse: unknown;
    if (method === "serp.density") {
      const zone = Deno.env.get("PULSE_BRIGHTDATA_SERP_ZONE") ?? "";
      const r = await fetch(`${GATEWAY}/request`, {
        method: "POST", headers: authHeaders,
        body: JSON.stringify({ zone, url: String(payload.serp_url ?? ""), format: "json" }),
      });
      providerResponse = await r.json();
      const ingest = await db.rpc("fn_brightdata_serp_density_signal", {
        p_user_id: tenant, p_product_id: payload.product_id, p_market: market,
        p_serp_response: providerResponse, p_dry_run: false,
      });
      return json({ ok: true, method, ingest: ingest.data });
    } else {
      const datasetId = Deno.env.get("PULSE_BRIGHTDATA_ECOMMERCE_DATASET_ID") ?? "";
      const trig = await fetch(`${GATEWAY}/datasets/v3/trigger?dataset_id=${encodeURIComponent(datasetId)}`, {
        method: "POST", headers: authHeaders, body: JSON.stringify(payload.inputs ?? []),
      });
      const trigJson = await trig.json() as Record<string, unknown>;
      // snapshot polling omitted here for brevity; finalised at live-enablement (progress -> snapshot).
      const ingest = await db.rpc("fn_brightdata_ecommerce_ingest", {
        p_user_id: tenant, p_market: market, p_product_id: payload.product_id,
        p_response: trigJson, p_dry_run: false,
      });
      return json({ ok: true, method, ingest: ingest.data });
    }
  } catch (e) {
    return json({ ok: false, reason: "provider_request_failed", detail: String(e) }, 502);
  }
});
