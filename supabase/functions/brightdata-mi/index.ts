// STRATELOQ — BE372/BE374. Bright Data market-intelligence edge adapter. PREPARED, deploy-ready, NOT yet deployed.
//
// FAIL-CLOSED by construction: no live Bright Data request occurs unless ALL gates pass, and they cannot pass until
// the founder (1) sets PULSE_BRIGHTDATA_API_KEY as a Supabase edge secret, (2) authorises a provider_call_budget,
// (3) confirms the Google Shopping source-use is permitted, and (4) flips fn_brightdata_integration_readiness
// live_calls_permitted. No scraping fallback; no raw payload returned to the client; derived-aggregate hand-off only.
//
// EXACT dashboard-generated contract (BE374, dataset gd_ltppk50q18kdw67omz, Google Shopping Discover-by-keyword, async):
//   Trigger:  POST https://api.brightdata.com/datasets/v3/trigger
//               ?dataset_id=gd_ltppk50q18kdw67omz
//               &custom_output_fields=url%2Cproduct_id%2Ctitle%2Crating%2Creviews_count%2Cdelivery_price%2Citem_price%2Ctotal_price%2Ccurrency%2Cproduct_specifications%2Ccountry%2Cbuying_options%2Cbrand
//               &notify=false&include_errors=true&type=discover_new&discover_by=keyword&limit_per_input=50
//             Header: Authorization: Bearer <API_KEY>, Content-Type: application/json
//             Body:   {"input":[{"keyword":"<kw>","country":"<CC>"}],"limit_per_input":50}
//             -> { "snapshot_id": "s_..." }
//   Poll:     GET https://api.brightdata.com/datasets/v3/progress/<snapshot_id>     (Bearer)   -> { status: running|ready|failed }
//   Retrieve: GET https://api.brightdata.com/datasets/v3/snapshot/<snapshot_id>?format=json   (Bearer)  -> [ record, ... ]
//   NOTE: the datasets endpoint does NOT use a zone (zone is only for the SERP /request endpoint). ~64 min async per input.
//
// Credits: 1 credit/record (scraper). limit_per_input=50 => <=50 records/credits per input. Zero cash on free tier.

import { createClient } from "jsr:@supabase/supabase-js@2";

const GATEWAY = "https://api.brightdata.com";
const ECOMMERCE_FIELDS =
  "url%2Cproduct_id%2Ctitle%2Crating%2Creviews_count%2Cdelivery_price%2Citem_price%2Ctotal_price%2Ccurrency%2Cproduct_specifications%2Ccountry%2Cbuying_options%2Cbrand";
const ALLOWED_METHODS = ["ecommerce.discover", "ecommerce.poll", "serp.density"] as const;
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

  let p: Record<string, unknown>;
  try { p = await req.json(); } catch { return json({ ok: false, reason: "bad_json" }, 400); }
  const method = String(p.method ?? "") as Method;
  if (!ALLOWED_METHODS.includes(method)) return json({ ok: false, reason: "method_not_allowed", allowed: ALLOWED_METHODS }, 400);

  // Secret saved under the Strateloq-branded name (BE377); PULSE_* kept as fallback (forward-only rebrand).
  const apiKey = Deno.env.get("Strateloq_BRIGHTDATA_API_KEY") ?? Deno.env.get("PULSE_BRIGHTDATA_API_KEY");
  const datasetId = Deno.env.get("Strateloq_BRIGHTDATA_ECOMMERCE_DATASET_ID") ?? Deno.env.get("PULSE_BRIGHTDATA_ECOMMERCE_DATASET_ID") ?? "gd_ltppk50q18kdw67omz";
  const authHeaders = { "authorization": `Bearer ${apiKey ?? ""}`, "content-type": "application/json" };

  try {
    if (method === "ecommerce.discover") {
      const tenant = String(p.tenant ?? ""), productId = String(p.product_id ?? "");
      const market = String(p.market ?? "").toUpperCase(), keyword = String(p.keyword ?? "");
      const idem = String(p.idempotency_key ?? "");
      // Honour a caller-supplied per-acquisition record cap (BE377 test = 5); begin() clamps to [1,50].
      const recLimit = Math.max(1, Math.min(Number(p.record_limit ?? 50) || 50, 50));
      // GATE: idempotent claim (readiness -> emergency-stop -> atomic market budget). Fail-closed; prevents duplicate dispatch.
      const { data: begin } = await db.rpc("fn_brightdata_acquisition_begin", {
        p_tenant: tenant, p_product_id: productId, p_market: market, p_keyword: keyword, p_idempotency_key: idem, p_record_limit: recLimit,
      });
      const b = begin as Record<string, unknown> | null;
      if (!b || !b.ok) return json({ ok: false, reason: (b?.reason ?? "begin_failed"), begin: b }, 200);
      if (b.resumed) return json({ ok: true, resumed: true, status: b.status, snapshot_id: b.snapshot_id, note: "no duplicate dispatch" });
      if (!apiKey) return json({ ok: false, reason: "no_credentials_fail_closed", note: "set PULSE_BRIGHTDATA_API_KEY" }, 200);
      // ONE async trigger. limit_per_input honours the acquisition's APPROVED record_limit (<=50), set by fn_brightdata_acquisition_begin.
      const lim = Math.max(1, Math.min(Number(b.record_limit ?? recLimit) || recLimit, 50));
      const qs = `dataset_id=${encodeURIComponent(datasetId)}&custom_output_fields=${ECOMMERCE_FIELDS}` +
        `&notify=false&include_errors=true&type=discover_new&discover_by=keyword&limit_per_input=${lim}`;
      const resp = await fetch(`${GATEWAY}/datasets/v3/trigger?${qs}`, {
        method: "POST", headers: authHeaders,
        body: JSON.stringify({ input: [{ keyword, country: market }], limit_per_input: lim }),
      });
      const trig = await resp.json() as Record<string, unknown>;
      const snapshotId = String(trig.snapshot_id ?? trig.snapshotId ?? "");
      if (!snapshotId) { await db.rpc("fn_brightdata_acquisition_update", { p_idempotency_key: idem, p_status: "FAILED" }); return json({ ok: false, reason: "no_snapshot_id", provider: trig }, 502); }
      await db.rpc("fn_brightdata_acquisition_update", { p_idempotency_key: idem, p_status: "TRIGGERED", p_snapshot_id: snapshotId });
      return json({ ok: true, snapshot_id: snapshotId, status: "TRIGGERED", note: "async ~64min; poll with ecommerce.poll; do NOT re-trigger" });
    }

    if (method === "ecommerce.poll") {
      const idem = String(p.idempotency_key ?? "");
      const matchTokens = Array.isArray(p.match_tokens) ? (p.match_tokens as string[]) : null;
      const { data: rows } = await db.from("brightdata_acquisition").select("*").eq("idempotency_key", idem).limit(1);
      const acq = (rows as Record<string, unknown>[] | null)?.[0];
      if (!acq) return json({ ok: false, reason: "acquisition_not_found" }, 404);
      if (!apiKey) return json({ ok: false, reason: "no_credentials_fail_closed" }, 200);
      const snapshotId = String(acq.snapshot_id ?? "");
      if (!snapshotId) return json({ ok: false, reason: "not_triggered_yet", status: acq.status }, 200);
      const prog = await (await fetch(`${GATEWAY}/datasets/v3/progress/${encodeURIComponent(snapshotId)}`, { headers: authHeaders })).json() as Record<string, unknown>;
      const st = String(prog.status ?? "").toLowerCase();
      if (st && st !== "ready" && st !== "done") { await db.rpc("fn_brightdata_acquisition_update", { p_idempotency_key: idem, p_status: "POLLING" }); return json({ ok: true, status: "POLLING", provider_status: st, note: "still processing; do NOT re-trigger" }); }
      const records = await (await fetch(`${GATEWAY}/datasets/v3/snapshot/${encodeURIComponent(snapshotId)}?format=json`, { headers: authHeaders })).json();
      const recCount = Array.isArray(records) ? records.length : 0;
      // normalize + persist via the fail-closed DB ingest (derived aggregates only; raw not displayed)
      const { data: ingest } = await db.rpc("fn_brightdata_ecommerce_ingest", {
        p_user_id: acq.tenant_id, p_market: acq.market, p_product_id: acq.product_id,
        p_response: records, p_match_tokens: matchTokens, p_dry_run: false,
      });
      await db.rpc("fn_brightdata_acquisition_update", { p_idempotency_key: idem, p_status: "INGESTED", p_records: recCount, p_credits: recCount });
      return json({ ok: true, status: "INGESTED", records: recCount, ingest });
    }

    // serp.density (optional, internal-reference only): /request + zone
    const zone = Deno.env.get("Strateloq_BRIGHTDATA_SERP_ZONE") ?? Deno.env.get("PULSE_BRIGHTDATA_SERP_ZONE") ?? "";
    if (!apiKey || !zone) return json({ ok: false, reason: "serp_not_configured_fail_closed" }, 200);
    const r = await fetch(`${GATEWAY}/request`, { method: "POST", headers: authHeaders, body: JSON.stringify({ zone, url: String(p.serp_url ?? ""), format: "json" }) });
    const serp = await r.json();
    const { data: dens } = await db.rpc("fn_brightdata_serp_density_signal", { p_user_id: p.tenant, p_product_id: p.product_id, p_market: String(p.market ?? "").toUpperCase(), p_serp_response: serp, p_dry_run: false });
    return json({ ok: true, method, density: dens });
  } catch (e) {
    return json({ ok: false, reason: "provider_request_failed", detail: String(e) }, 502);
  }
});
